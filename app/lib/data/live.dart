// The page's single data source: a snapshot from the server.
// It tries the stream first (SSE, one snapshot after each server poll); if the
// stream never opens it falls back to polling /api/nodes at the server's pace.
// When a stream that worked is lost, the page shows its data as old until it is
// back: EventSource reconnects on its own after a lost connection, and is opened
// again from here after an answer that closes it for good (502 from a proxy).
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../platform/sse.dart';
import '../platform/sse_types.dart';
import 'api.dart';
import 'model.dart';
import 'stats.dart' as stats;
import 'status.dart';

/// How the page talks to the server. Tests override [apiProvider].
class Api {
  Api({http.Client? client, Uri? base, this.sse = openSse}) : client = client ?? http.Client(), base = base ?? Uri.base;
  final http.Client client;

  /// the page's own origin: the API is always same-origin
  final Uri base;
  final SseConnection? Function(Uri, {required SseListener onSnapshot, required SseErrorListener onError}) sse;

  Uri url(String path) => base.resolve(path);

  Future<Snapshot> nodes() async {
    final r = await client.get(url('/api/nodes'), headers: {'Cache-Control': 'no-store'});
    if (r.statusCode != 200) throw http.ClientException('HTTP ${r.statusCode}', r.request?.url);
    return Snapshot.fromJson(jsonDecode(utf8.decode(r.bodyBytes)) as Json);
  }

  Future<WhoAmI?> whoami() async {
    try {
      final r = await client.get(url('/api/whoami'), headers: {'Cache-Control': 'no-store'});
      return r.statusCode == 200 ? WhoAmI.fromJson(jsonDecode(utf8.decode(r.bodyBytes)) as Json) : null;
    } catch (_) {
      return null; // the viewer stays anonymous: the page works anyway
    }
  }
}

final apiProvider = Provider<Api>((ref) => Api());

class LiveState {
  const LiveState({this.snap, this.me, this.waitingForMe = false, this.offline = false, this.receivedAt = 0});

  /// the network; null until the server has read it once
  final Snapshot? snap;

  /// who is watching; null until the server says it
  final WhoAmI? me;

  /// [me] may still arrive: a choice that depends on it can wait. Not for
  /// long: see [LiveController.meWait].
  final bool waitingForMe;

  /// the server is not responding (browser side)
  final bool offline;

  /// browser clock when the last snapshot arrived (0 = never)
  final int receivedAt;

  LiveState copyWith({Snapshot? snap, WhoAmI? me, bool? waitingForMe, bool? offline, int? receivedAt}) => LiveState(
    snap: snap ?? this.snap,
    me: me ?? this.me,
    waitingForMe: waitingForMe ?? this.waitingForMe,
    offline: offline ?? this.offline,
    receivedAt: receivedAt ?? this.receivedAt,
  );
}

class LiveController extends Notifier<LiveState> {
  SseConnection? _sse;

  /// one of the streams has worked: this server has them
  bool _streams = false;

  /// how many times in a row the stream was opened again without an answer
  int _retries = 0;
  Timer? _reopen;
  Timer? _poll;
  Timer? _meTimer;
  Timer? _meRetry;
  bool _asking = false;
  bool _disposed = false;

  /// from the first data, how long to wait for who is watching
  static const Duration meWait = Duration(seconds: 2);

  static const _firstRetry = Duration(seconds: 1);
  static const _longestRetry = Duration(seconds: 30);

  @override
  LiveState build() {
    ref.onDispose(() {
      _disposed = true;
      _sse?.close();
      _reopen?.cancel();
      _poll?.cancel();
      _meTimer?.cancel();
      _meRetry?.cancel();
    });
    Future.microtask(_start);
    return const LiveState(waitingForMe: true);
  }

  Api get _api => ref.read(apiProvider);

  void _start() {
    if (_disposed) return;
    unawaited(_askMe());
    _openStream();
    if (_sse == null) _pollNow();
  }

  Future<void> _askMe() async {
    if (_asking) return;
    _asking = true;
    final me = await _api.whoami();
    _asking = false;
    if (_disposed) return;
    if (me != null) {
      state = state.copyWith(me: me, waitingForMe: false);
    } else if (state.waitingForMe && state.snap != null) {
      // the page is waiting for it: not only at the next snapshot
      _meRetry = Timer(const Duration(milliseconds: 500), _askMe);
    }
  }

  void _openStream() {
    _sse = _api.sse(
      _api.url('/api/stream'),
      onSnapshot: (data) {
        _streams = true;
        _retries = 0;
        try {
          accept(Snapshot.fromJson(jsonDecode(data) as Json));
        } catch (_) {
          // a malformed event: keep the last good snapshot
        }
      },
      onError: (opened, {closed = false}) {
        if (_disposed) return;
        if (!opened && !_streams) {
          // never opened: no stream on this server → polling
          _sse?.close();
          _sse = null;
          _pollNow();
          return;
        }
        state = state.copyWith(offline: true);
        if (!closed) return;
        _sse?.close();
        _sse = null;
        final wait = _firstRetry * (1 << _retries.clamp(0, 10));
        _retries++;
        _reopen?.cancel();
        _reopen = Timer(wait < _longestRetry ? wait : _longestRetry, _openStream);
      },
    );
  }

  Future<void> _pollNow() async {
    if (_disposed) return;
    try {
      accept(await _api.nodes());
    } catch (_) {
      if (!_disposed) state = state.copyWith(offline: true);
    }
    if (_disposed) return;
    // a server that has just started has something to say in a moment
    final starting = state.snap == null && !state.offline;
    _poll = Timer(Duration(seconds: starting ? 2 : state.snap?.pollSeconds ?? 20), _pollNow);
  }

  /// a new snapshot from the stream or a poll
  void accept(Snapshot s) {
    if (_disposed) return;
    var next = s;
    if (s.updatedAt == null) {
      // the server has not read the network yet: it has just started. What the
      // page already knows is better than nothing.
      final known = state.snap;
      if (s.error == null) {
        if (known == null) state = state.copyWith(offline: false);
        return;
      }
      if (known?.updatedAt != null) next = known!.withError(s.error);
    }
    state = state.copyWith(snap: next, offline: false, receivedAt: DateTime.now().millisecondsSinceEpoch);
    if (state.me != null) return;
    unawaited(_askMe());
    if (state.waitingForMe) _meTimer ??= Timer(meWait, () => state = state.copyWith(waitingForMe: false));
  }
}

final liveProvider = NotifierProvider<LiveController, LiveState>(LiveController.new);

/// Wall clock, ticking once a second. Pages do not watch it: only the small
/// "5 min ago" texts do (ClockText), and what is worked out from it below.
class Clock extends Notifier<int> {
  @override
  int build() {
    final t = Timer.periodic(const Duration(seconds: 1), (_) => state = DateTime.now().millisecondsSinceEpoch);
    ref.onDispose(t.cancel);
    return DateTime.now().millisecondsSinceEpoch;
  }
}

final clockProvider = NotifierProvider<Clock, int>(Clock.new);

/// What is worked out from the clock but changes rarely: [Ref] is worked out
/// again only when [pick] gives something else. (Watching the clock from a
/// provider would ask for a frame every second.)
extension _Rarely on Ref {
  int now(Object Function(int now) pick) {
    final now = read(clockProvider);
    final before = pick(now);
    listen(clockProvider, (_, next) {
      if (pick(next) != before) invalidateSelf();
    });
    return now;
  }
}

/// Midnight at the start of today: changes once a day.
final todayProvider = Provider<DateTime>((ref) {
  DateTime day(int t) {
    final d = DateTime.fromMillisecondsSinceEpoch(t);
    return DateTime(d.year, d.month, d.day);
  }

  return day(ref.now(day));
});

/// Everything the pages need, derived once per snapshot.
class NetworkView {
  NetworkView(this.snap, WhoAmI? whoami, this.now)
    : hub = snap.nodes.where((n) => n.hub).firstOrNull,
      devices = snap.nodes.where((n) => !n.hub).map((n) => toDevice(n, now)).toList(),
      typical = stats.typicalLatency(snap.nodes),
      availability = stats.availability(snap.nodes, now),
      counts = countsOf(snap.nodes, now) {
    me = switch (whoami) {
      null => null,
      WhoAmI(:final id?) => byId(id),
      // the server knew nobody at this address when it was asked: it may have
      // just started, or the device may have joined since
      WhoAmI(:final ip) => devices.where((d) => d.node.ips.contains(ip)).firstOrNull,
    };
    myOwner = me?.owner;
    people = groupPeople(devices, myOwner);
  }

  final Snapshot snap;

  /// when the snapshot arrived: the "now" of everything counted in hours or
  /// days, so that a page changes with the data and not with the clock
  final int now;
  final NetNode? hub;

  /// every device except the hub, active and inactive (filter with `active`)
  final List<Device> devices;

  /// the viewer's device, when the viewer is a member
  late final Device? me;
  late final String? myOwner;
  late final List<Person> people;

  /// median of per-device medians: the one "typical latency" of the whole UI
  final double? typical;

  /// mean 24 h uptime of the devices active in the last 24 h
  final double? availability;
  final Counts counts;

  Device? byId(String id) => devices.where((d) => d.id == id).firstOrNull;
}

final networkProvider = Provider<NetworkView?>((ref) {
  final (snap, me, at) = ref.watch(liveProvider.select((s) => (s.snap, s.me, s.receivedAt)));
  return snap == null ? null : NetworkView(snap, me, at == 0 ? DateTime.now().millisecondsSinceEpoch : at);
});

/// Worked out again when the data changes, and when it becomes too old.
final problemProvider = Provider<Problem?>((ref) {
  final live = ref.watch(liveProvider);
  final now = ref.now((t) => isStale(receivedAt: live.receivedAt, pollSeconds: live.snap?.pollSeconds, now: t));
  return problemOf(snap: live.snap, receivedAt: live.receivedAt, now: now, offline: live.offline);
});

// The single global verdict ("Everything works", "Netmap can't be reached"…).
// Pure: snapshot + clocks in, a structured verdict out; the words are chosen
// by the UI.
//
// Priority (the first that applies wins):
//   1. stale data: the browser can't reach the server, or ZTNET isn't answering → danger
//   2. a netdrop (several devices dropped together) in the last hour           → danger
//   3. the hub's ZeroTier is on TCP fallback, or TCP relay is forced            → warn
//   4. some online devices go through a relay                                   → warn
//   5. all good                                                                 → ok
import 'api.dart';
import 'model.dart';
import 'stats.dart';

enum Tone { ok, warn, danger, neutral }

sealed class Reason {
  const Reason();
}

class Loading extends Reason {
  const Loading();
}

/// [ztnet]: the server answers but ZTNET doesn't. [since]: when the data shown
/// was taken (epoch ms), [ageSec]: how old that was when this was worked out.
class Stale extends Reason {
  const Stale({required this.ztnet, this.since, this.ageSec, this.error});
  final bool ztnet;
  final int? since;
  final int? ageSec;
  final String? error;
}

class NetDrop extends Reason {
  const NetDrop({this.count, required this.t});
  final int? count;
  final int t;
}

class TcpFallback extends Reason {
  const TcpFallback();
}

class ForceTcp extends Reason {
  const ForceTcp();
}

class Relayed extends Reason {
  const Relayed(this.count);
  final int count;
}

class AllGood extends Reason {
  const AllGood();
}

/// How many devices (the hub excluded) are in each status: the one count that
/// lanes, filters and the Network page read.
class Counts {
  const Counts(this._by, {this.atHome = 0, this.internet = 0});
  final Map<DeviceStatus, int> _by;

  int of(DeviceStatus s) => _by[s] ?? 0;

  /// the statuses some device is in, in order
  Iterable<DeviceStatus> get present => DeviceStatus.values.where((s) => of(s) > 0);

  int get total => _by.values.fold(0, (a, b) => a + b);

  /// online or seen within 7 days
  int get active => total - inactive;
  int get online => active - offline;

  /// with a direct path, in the hub's network or over the internet; the
  /// one-way ones too, which still have it
  int get direct => atHome + internet;
  final int atHome;
  final int internet;
  int get relay => of(DeviceStatus.relay);
  int get oneWay => of(DeviceStatus.oneWay);

  /// online, but whether direct or relayed is unknown (no local ZeroTier data)
  int get unknown => of(DeviceStatus.online);
  int get offline => of(DeviceStatus.offline);

  /// offline for more than 7 days (or never seen)
  int get inactive => of(DeviceStatus.inactive);
}

Counts countsOf(Iterable<NetNode> nodes, int now) {
  final by = <DeviceStatus, int>{};
  var lan = 0, wan = 0;
  for (final n in nodes) {
    if (n.hub) continue;
    final s = statusOf(linkStateOf(n), active: isActive(n, now));
    by[s] = (by[s] ?? 0) + 1;
    if (n.online && !n.relayed) {
      if (n.link == Link.lan) lan++;
      if (n.link == Link.wan) wan++;
    }
  }
  return Counts(by, atHome: lan, internet: wan);
}

class Verdict {
  const Verdict({required this.tone, required this.reason, this.ageSec, required this.pollSeconds, required this.counts});
  final Tone tone;
  final Reason reason;

  /// seconds since the browser received the last snapshot (null before the first)
  final int? ageSec;
  final int pollSeconds;
  final Counts counts;
}

/// data older than this many polls (and at least a minute) counts as stale
const _stalePolls = 3;
const _staleMinSec = 60;
const _defaultPoll = 20;

/// Whether the last snapshot, received at [receivedAt], is too old to trust.
bool isStale({required int receivedAt, required int? pollSeconds, required int now}) {
  if (receivedAt <= 0) return false;
  final polls = _stalePolls * (pollSeconds ?? _defaultPoll);
  return now - receivedAt > 1000 * (polls > _staleMinSec ? polls : _staleMinSec);
}

Verdict verdict({required Snapshot? snap, required int receivedAt, required int now, required bool offline}) {
  final pollSeconds = snap?.pollSeconds ?? _defaultPoll;
  final ageSec = receivedAt > 0 ? ((now - receivedAt) / 1000).round().clamp(0, 1 << 31) : null;
  final counts = countsOf(snap?.nodes ?? const [], now);
  Verdict out(Tone tone, Reason r) => Verdict(tone: tone, reason: r, ageSec: ageSec, pollSeconds: pollSeconds, counts: counts);

  if (snap == null) return offline ? out(Tone.danger, const Stale(ztnet: false)) : out(Tone.neutral, const Loading());

  if (offline || isStale(receivedAt: receivedAt, pollSeconds: pollSeconds, now: now)) {
    return out(Tone.danger, Stale(ztnet: false, since: receivedAt > 0 ? receivedAt : null, ageSec: ageSec));
  }
  if (snap.error != null) {
    // the server answers but serves the last good ZTNET data: its age is updatedAt
    final upd = snap.updatedAt;
    final age = upd == null ? null : ((now - upd) / 1000).round().clamp(0, 1 << 31);
    return out(Tone.danger, Stale(ztnet: true, since: upd, ageSec: age, error: snap.error));
  }

  final drops = snap.events.where((e) => e.kind == EventKind.netdrop && now - e.t <= hourMs).toList()..sort((a, b) => b.t.compareTo(a.t));
  if (drops.isNotEmpty) return out(Tone.danger, NetDrop(count: drops.first.count, t: drops.first.t));

  final zt = snap.health?.zt;
  if (zt?.tcpFallback ?? false) return out(Tone.warn, const TcpFallback());
  if (zt?.forceTcpRelay ?? false) return out(Tone.warn, const ForceTcp());
  if (counts.relay > 0) return out(Tone.warn, Relayed(counts.relay));
  return out(Tone.ok, const AllGood());
}

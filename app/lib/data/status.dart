// How many devices are in each state, and what is wrong with the network or with
// the data, if anything. Pure: snapshot and clocks in; the words are chosen by
// the UI.
import 'api.dart';
import 'model.dart';
import 'stats.dart';

/// How many devices (the hub excluded) are in each status: the one count that
/// lanes, filters and the Network page read.
class Counts {
  const Counts(this._by);
  final Map<DeviceStatus, int> _by;

  int of(DeviceStatus s) => _by[s] ?? 0;

  /// the statuses some device is in, in order
  Iterable<DeviceStatus> get present => DeviceStatus.values.where((s) => of(s) > 0);

  int get total => _by.values.fold(0, (a, b) => a + b);

  /// online or seen within 7 days
  int get active => total - inactive;
  int get online => active - of(DeviceStatus.offline);

  /// offline for more than 7 days (or never seen)
  int get inactive => of(DeviceStatus.inactive);
}

Counts countsOf(Iterable<NetNode> nodes, int now) {
  final by = <DeviceStatus, int>{};
  for (final n in nodes) {
    if (n.hub) continue;
    by.update(statusOf(linkStateOf(n), active: isActive(n, now)), (c) => c + 1, ifAbsent: () => 1);
  }
  return Counts(by);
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

/// What the banner on every page says.
sealed class Problem {
  const Problem();
}

/// The data is old. [ztnet]: the server answers but ZTNET doesn't. [since]:
/// when the data shown was taken (epoch ms).
class Stale extends Problem {
  const Stale({required this.ztnet, this.since});
  final bool ztnet;
  final int? since;
}

/// Several devices dropped together.
class NetDrop extends Problem {
  const NetDrop(this.count);
  final int? count;
}

/// The first that applies: old data, then devices that dropped together in the
/// last hour. Null when nothing is wrong, or nothing has arrived yet.
Problem? problemOf({required Snapshot? snap, required int receivedAt, required int now, required bool offline}) {
  if (snap == null) return offline ? const Stale(ztnet: false) : null;
  if (offline || isStale(receivedAt: receivedAt, pollSeconds: snap.pollSeconds, now: now)) {
    return Stale(ztnet: false, since: receivedAt > 0 ? receivedAt : null);
  }
  // the server answers but serves the last good ZTNET data: its age is updatedAt
  if (snap.error != null) return Stale(ztnet: true, since: snap.updatedAt);

  final drops = snap.events.where((e) => e.kind == EventKind.netdrop && now - e.t <= hourMs).toList()..sort((a, b) => b.t.compareTo(a.t));
  return drops.isEmpty ? null : NetDrop(drops.first.count);
}

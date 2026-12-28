// Words for model values, in one place so every page uses the same name for
// the same concept (see GLOSSARY.md).
import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../data/api.dart';
import '../data/model.dart';
import '../data/naming.dart';
import 'app_localizations.dart';

extension Words on L {
  String state(LinkState s) => switch (s) {
    // at home or over the internet: both simply direct (where it goes
    // through is a technical detail of the device)
    LinkState.atHome || LinkState.internet => stateDirect,
    LinkState.online => stateOnline,
    LinkState.relay => stateRelay,
    LinkState.oneWay => stateOneWay,
    LinkState.offline => stateOffline,
  };

  /// the word of a lane, a filter, a device's second line
  String status(DeviceStatus s) => switch (s) {
    DeviceStatus.direct => stateDirect,
    DeviceStatus.online => stateOnline,
    DeviceStatus.relay => stateRelay,
    DeviceStatus.oneWay => stateOneWay,
    DeviceStatus.offline => stateOffline,
    DeviceStatus.inactive => stateInactive,
  };

  /// a device in words, for screen readers: its name, whether it is yours,
  /// whose it is, how it is connected
  String deviceLabel(Device d, {bool you = false}) =>
      [d.name, if (you) this.you, d.ownerLabel, state(d.state), if (!d.active) stateInactive].join(', ');

  /// "5 min ago" for an epoch-ms time, relative to [now]
  String ago(int t, int now) {
    final s = ((now - t) / 1000).clamp(0, double.infinity);
    if (s < 10) return agoNow;
    if (s < 90) return agoSeconds(s.round());
    if (s < 3600) return agoMinutes((s / 60).round());
    if (s < 86400) return agoHours((s / 3600).round());
    final d = (s / 86400).round();
    return d == 1 ? agoYesterday : agoDays(d);
  }
}

extension MoreWords on L {
  String type(DeviceType t) => switch (t) {
    DeviceType.pc => typePc,
    DeviceType.laptop => typeLaptop,
    DeviceType.phone => typePhone,
    DeviceType.tablet => typeTablet,
    DeviceType.tv => typeTv,
    DeviceType.server => typeServer,
    DeviceType.console => typeConsole,
    DeviceType.iot => typeIot,
  };

  /// "2 phones" as its number and its word
  (String count, String word) typeCount(DeviceType t, int count) {
    final text = devicesOfType(t.name, count);
    final space = text.indexOf(' ');
    return (text.substring(0, space), text.substring(space + 1));
  }

  /// a length of time: "5 minutes", "3 hours", "2 days", "4 months"
  String duration(double seconds) {
    final s = seconds.clamp(0, double.infinity);
    if (s < 3600) return durMinutes(math.max(1, (s / 60).round()));
    if (s < 86400) return durHours((s / 3600).round());
    final d = s / 86400;
    if (d < 31) return durDays(d.round());
    if (d < 365) return durMonths((d / 30.4).round());
    return durYears((d / 365).round());
  }

  /// the paths of a device, as far as they are known: how many answer, how many
  /// do not ([broken] comes from the metrics, which may be off), over what
  String paths(int active, int? broken, int? family) => active == 0 && (broken ?? 0) == 0
      ? dtPathsNone
      : [dtPathsActive(active), if (broken != null) dtPathsBroken(broken), if (family != null) 'IPv$family'].join(', ');

  /// "98,7 %" / "98.7%"
  String pct(double v, {int digits = 1}) =>
      NumberFormat.decimalPercentPattern(locale: localeName, decimalDigits: v >= .999 || v == 0 ? 0 : digits).format(v);

  String number(num v) => NumberFormat.decimalPattern(localeName).format(v);

  String compact(num v) => NumberFormat.compact(locale: localeName).format(v);

  String bytes(num v) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var x = v.toDouble();
    var i = 0;
    while (x >= 1000 && i < units.length - 1) {
      x /= 1000;
      i++;
    }
    return '${NumberFormat.decimalPatternDigits(locale: localeName, decimalDigits: x < 10 && i > 0 ? 1 : 0).format(x)} ${units[i]}';
  }

  String day(DateTime d, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final dd = DateTime(d.year, d.month, d.day);
    if (dd == today) return this.today;
    // (not 24 hours before: a day in which the clocks change has 23 or 25)
    if (dd == DateTime(now.year, now.month, now.day - 1)) return yesterday;
    return DateFormat.MMMMEEEEd(localeName).format(d);
  }

  String time(int t) => DateFormat.Hm(localeName).format(DateTime.fromMillisecondsSinceEpoch(t));

  String date(int t) => DateFormat.yMMMd(localeName).format(DateTime.fromMillisecondsSinceEpoch(t));

  /// an event's sentence and, when there is one, its data (never advice)
  (String title, String? sub) event(NetEvent e) {
    final name = e.name ?? someDevice;
    return switch (e.kind) {
      EventKind.offline => (evOffline(name), null),
      EventKind.online => (evOnline(name), null),
      EventKind.relay => (evRelay(name), null),
      EventKind.direct => (evDirect(name), null),
      EventKind.spike => (evSpike(name), e.detail),
      EventKind.pending => (evPending(name), e.detail != null ? revoked : null),
      // who dropped, by name
      EventKind.netdrop => (e.count == null ? evNetdropMany : evNetdrop(e.count!), e.detail),
    };
  }

  /// an event's sentence in pieces, the device's name marked
  List<(String text, bool isName)> eventParts(NetEvent e) {
    // a name can also be part of a word of the sentence: it is found by a mark
    const mark = '\u0001';
    final (sentence, _) = event(NetEvent(t: e.t, kind: e.kind, name: mark, count: e.count));
    final name = e.name ?? someDevice;
    return [
      for (final (i, part) in sentence.split(mark).indexed) ...[if (i > 0) (name, true), if (part.isNotEmpty) (part, false)],
    ];
  }

  /// why the hub's local ZeroTier service can't be read, in plain words
  String localReason(String? reason) => switch (reason) {
    'token-unreadable' => netLocalTokenUnreadable,
    'token-missing' => netLocalTokenMissing,
    'refused' => netLocalRefused,
    'timeout' => netLocalTimeout,
    'unauthorized' => netLocalUnauthorized,
    _ => netNoLocal,
  };
}

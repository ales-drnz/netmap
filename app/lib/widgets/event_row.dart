// One thing that happened: when, its sentence with the device's name, and its
// value if it has one.
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/model.dart';
import '../data/stats.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import 'clock_text.dart';
import 'segmented_list.dart';
import 'tone_block.dart';

/// The icon of an event, and the link state whose colour it has.
(IconData, DeviceStatus) _look(EventKind k) => switch (k) {
  EventKind.offline => (Symbols.power_settings_new_rounded, DeviceStatus.offline),
  EventKind.online => (Symbols.power_rounded, DeviceStatus.direct),
  EventKind.relay => (Symbols.alt_route_rounded, DeviceStatus.relay),
  EventKind.direct => (Symbols.bolt_rounded, DeviceStatus.direct),
  EventKind.spike => (Symbols.speed_rounded, DeviceStatus.oneWay),
  EventKind.pending => (Symbols.person_add_rounded, DeviceStatus.online),
  EventKind.netdrop => (Symbols.group_off_rounded, DeviceStatus.oneWay),
};

/// In a [SegmentedList].
class EventRow extends StatelessWidget {
  const EventRow({super.key, required this.event, this.onPressed, this.inDevice = false});
  final NetEvent event;

  /// opens its device; null when it has none, or in the device itself
  final VoidCallback? onPressed;

  /// among the events of one device: the time goes last
  final bool inDevice;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final e = event;
    final (icon, status) = _look(e.kind);
    final (_, detail) = l.event(e);
    // a latency is a value; who dropped, or "revoked", is a second line
    final value = e.kind == EventKind.spike ? detail : null;
    final sub = e.kind == EventKind.spike ? null : detail;
    final phone = WindowSize.of(context) == WindowSize.compact;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    // with large text the value and the time go under the sentence
    final large = scale > 1.3;
    final timeLast = inDevice || phone;
    return Segment(
      minHeight: 64,
      onPressed: onPressed,
      child: Builder(
        builder: (context) {
          final time = ClockText(
            (l, now) => now - e.t < dayMs ? l.ago(e.t, now) : l.time(e.t),
            textAlign: timeLast && !large ? TextAlign.end : null,
            style: AppText.body.copyWith(color: context.dim, fontFeatures: const [FontFeature.tabularFigures()]),
          );
          return Row(
            spacing: phone ? 12 : Gaps.row,
            children: [
              if (!timeLast && !large) SizedBox(width: 88 * scale, child: time),
              Icon(icon, fill: 1, color: context.links.of(status).mark),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          for (final (text, isName) in l.eventParts(e))
                            TextSpan(text: text, style: isName ? AppText.sentence.weight(700) : null),
                        ],
                      ),
                      style: AppText.sentence,
                    ),
                    if (sub != null) Text(sub, style: AppText.small.copyWith(color: context.dim)),
                    if (large) ...[if (value != null) Text(value, style: AppText.eventValueSmall), time],
                  ],
                ),
              ),
              if (value != null && !large) Text(value, style: phone ? AppText.eventValueSmall : AppText.eventValue),
              if (timeLast && !large)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 84 * scale),
                  child: time,
                ),
            ],
          );
        },
      ),
    );
  }
}

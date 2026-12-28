// A device in a list: its shape, its name, how it is connected, its address.
import 'package:material_ui/material_ui.dart';

import '../data/model.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import 'clock_text.dart';
import 'link_shape.dart';
import 'segmented_list.dart';
import 'shape_travel.dart';
import 'tag.dart';
import 'tone_block.dart';

/// In a [SegmentedList].
class DeviceRow extends StatelessWidget {
  const DeviceRow({super.key, required this.device, required this.onPressed, this.you = false, this.selected = false});
  final Device device;
  final VoidCallback onPressed;

  /// your own device: a tag beside its name
  final bool you;

  /// it is open beside the list
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    final d = device;
    final seen = d.node.lastSeen;
    // with large text the address goes under the name
    final below = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    BuildContext? shape;
    return Segment(
      selected: selected,
      onPressed: () {
        if (shape case final from? when from.mounted) departShape(from, d.id);
        onPressed();
      },
      // the colours are the row's own
      child: Builder(
        builder: (context) {
          final dim = AppText.small.copyWith(color: context.dim);
          final address = d.ip == null
              ? null
              : Text(
                  d.ip!,
                  maxLines: below ? null : 1,
                  overflow: below ? null : TextOverflow.ellipsis,
                  style: AppText.monoTiny.copyWith(color: context.dim),
                );
          return Row(
            spacing: Gaps.row,
            children: [
              Builder(
                builder: (context) {
                  shape = context;
                  return LinkShape.device(d, size: 44);
                },
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(d.name, style: AppText.name),
                        if (you) Tag(l.you, color: c.primary, foreground: c.onPrimary, small: true),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        Text(
                          l.status(d.status),
                          style: AppText.smallStrong.copyWith(color: selected ? null : context.links.of(d.status).word),
                        ),
                        if (!d.online)
                          seen == null ? Text(l.neverSeen, style: dim) : ClockText((l, now) => l.lastSeen(l.ago(seen, now)), style: dim)
                        else if (d.median != null)
                          Text(l.latencyMs(d.median!.round()), style: dim),
                      ],
                    ),
                    if (below) ?address,
                  ],
                ),
              ),
              // room for any IPv4; of an IPv6 only the start, so that the name
              // keeps its room (the details have it whole)
              if (!below && address != null)
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.textScalerOf(context).scale(110)),
                  child: address,
                ),
            ],
          );
        },
      ),
    );
  }
}

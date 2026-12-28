// When each device was online in the last 24 hours.
import 'package:material_ui/material_ui.dart';

import '../../data/model.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/words.dart';
import '../../widgets/charts.dart';
import 'parts.dart';

class AvailabilitySection extends StatelessWidget {
  const AvailabilitySection({super.key, required this.devices, this.first = false});
  final List<Device> devices;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final columns = ChartColumns.devices(context);
    return BoxSection(
      title: l.dtAvailability,
      first: first,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final d in devices)
            Semantics(
              container: true,
              label: [d.name, if (d.node.uptime != null) l.dtAvailPct(l.pct(d.node.uptime!))].join(': '),
              excludeSemantics: true,
              child: ChartRow(
                columns: columns,
                name: d.name,
                track: AvailabilityStrip(beats: d.node.beats, height: 20, ends: false, semanticLabel: ''),
                value: d.node.uptime == null ? '' : l.pct(d.node.uptime!),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(left: columns.before, right: columns.after, top: 4),
            child: const AvailabilityEnds(),
          ),
        ],
      ),
    );
  }
}

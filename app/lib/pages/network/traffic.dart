// How much goes through the network in 30 days, and whose it is.
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/words.dart';
import '../../theme/theme.dart';
import '../../widgets/charts.dart';
import '../../widgets/tone_block.dart';
import 'figures.dart';
import 'parts.dart';

class TrafficSection extends StatelessWidget {
  const TrafficSection({super.key, required this.traffic});

  /// null when metrics are off
  final TrafficDays? traffic;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final t = traffic;
    if (t == null) {
      return BoxSection(
        title: l.netTraffic,
        child: Builder(
          builder: (context) => Text(l.netMetricsOff, style: AppText.body.copyWith(color: context.dim)),
        ),
      );
    }
    final total = t.udp + t.tcp;
    final share = l.netTcpShare(l.pct(total == 0 ? 0 : t.tcp / total));
    return BoxSection(
      title: l.netTraffic,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.bytes(total), style: AppText.statWide),
          // a new network: metrics are on, and nothing went through yet
          if (total > 0) ...[
            const SizedBox(height: 12),
            DailyBars(values: t.udpDays, split: t.tcpDays, semanticLabel: '${l.netTraffic}: ${l.bytes(total)}, $share'),
            ChartKey(
              items: [
                (color: context.colors.primary, text: 'UDP ${l.bytes(t.udp)}', dashed: false),
                (color: context.links.relay.mark, text: 'TCP ${l.bytes(t.tcp)}, $share', dashed: false),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class PeopleTrafficSection extends StatelessWidget {
  const PeopleTrafficSection({super.key, required this.people});

  /// the most first
  final List<(String person, int packets)> people;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final columns = ChartColumns(context, name: 72, value: 56);
    return BoxSection(
      title: l.netTop,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (person, packets) in people)
            MergeSemantics(
              child: ChartRow(
                columns: columns,
                name: person,
                nameStyle: AppText.body,
                track: RankBar(packets / people.first.$2),
                value: l.compact(packets),
              ),
            ),
        ],
      ),
    );
  }
}

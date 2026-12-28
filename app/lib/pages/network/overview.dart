// The network in short: its figures and its id on the left; the hub's
// service, the kinds of device and the versions on the right.
import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/naming.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/words.dart';
import '../../theme/theme.dart';
import '../../widgets/fact_row.dart';
import '../../widgets/link_shape.dart';
import '../../widgets/number_hero.dart';
import '../../widgets/section.dart';
import '../../widgets/segmented_list.dart';
import '../../widgets/tone_block.dart';
import 'figures.dart';
import 'parts.dart';

/// Who is online, the figures, the id. One under the other, or in pairs from
/// 600 to 1079.
class NetworkHead extends StatelessWidget {
  const NetworkHead(this.figures, {super.key});
  final NetworkFigures figures;

  /// the window where the id fits on one line in half of it
  static const double _factsFrom = 668;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final net = figures.net, snap = net.snap, k = net.counts;
    final pairs = WindowSize.of(context) == WindowSize.medium && MediaQuery.textScalerOf(context).scale(1) <= 1.3;

    final hero = NumberHero(
      value: k.online,
      outOf: k.active,
      label: l.netOnlineNow,
      note: k.inactive > 0 ? l.inactiveShort(k.inactive) : null,
    );
    final rows = [
      if (net.typical case final ms?)
        _Figure(
          l.netTypical,
          l.latencyMs(ms.round()),
          note: switch (figures.week) {
            final w? => l.netVsWeek('${w >= 0 ? '+' : '−'}${l.pct(w.abs(), digits: 0)}'),
            _ => null,
          },
        ),
      if (net.availability case final a?) _Figure(l.netAvailability, l.pct(a)),
      _Figure(l.netOutages, '${figures.drops}'),
    ];
    final width = pairs ? 88.0 : null;
    final facts = [
      FactRow(label: l.netId, value: snap.networkId, mono: true, copy: snap.networkId, labelWidth: width),
      if (snap.net case NetConfig(:final private, :final creationTime) when private != null || creationTime != null)
        FactRow(
          label: switch (private) {
            null => '',
            true => l.netPrivate,
            false => l.netPublic,
          },
          value: creationTime == null ? '' : l.netCreated(l.date(creationTime)),
          labelWidth: width,
        ),
    ];

    if (!pairs) {
      return Blocks(
        children: [
          hero,
          SegmentedList(children: rows),
          SegmentedList(children: facts),
        ],
      );
    }
    return Blocks(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              Expanded(child: hero),
              // as tall as the number beside them
              Expanded(
                child: SegmentedList(children: [for (final r in rows) Expanded(child: r)]),
              ),
            ],
          ),
        ),
        if (MediaQuery.widthOf(context) < _factsFrom)
          SegmentedList(children: facts)
        else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gaps.segment,
              children: [
                for (final (i, fact) in facts.indexed)
                  Expanded(
                    // a list goes down: here its two rows are side by side, and
                    // the corners are those of the pair
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.colors.surfaceContainer,
                        borderRadius: segmentCorners(i, facts.length, axis: Axis.horizontal),
                      ),
                      child: Center(
                        child: SegmentedList(color: Colors.transparent, children: [fact]),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A number and what it is.
class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, {this.note});
  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) => Segment(
    child: Row(
      spacing: Gaps.row,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.body),
              if (note != null) Text(note!, style: AppText.small.copyWith(color: context.dim)),
            ],
          ),
        ),
        Text(value, style: AppText.stat),
      ],
    ),
  );
}

/// The ZeroTier service of the hub.
class HubSection extends StatelessWidget {
  const HubSection({super.key, required this.snap, required this.hubName});
  final Snapshot snap;
  final String hubName;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final links = context.links;
    final zt = snap.health?.zt;
    if (zt == null) {
      return BoxSection(
        title: l.netHubTitle(hubName),
        child: Text(l.netNoLocal, style: AppText.body),
      );
    }
    String word(bool? v, String on, String off) => v == null ? l.netUnknown : (v ? on : off);
    final version = zt.version ?? l.netUnknown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l.netHubTitle(hubName)),
        SegmentedList(
          children: [
            FactRow(
              label: l.netService,
              value: zt.online ? l.netOnline : l.netNotOnline,
              strong: true,
              valueColor: zt.online ? links.direct.mark : links.oneWay.mark,
            ),
            FactRow(label: l.dtVersion, value: zt.port == null ? version : l.netVersionPort(version, '${zt.port}')),
            FactRow(
              label: l.netTcpFallback,
              value: word(zt.tcpFallback, l.netActive, l.netInactive),
              valueColor: zt.tcpFallback ? links.relay.mark : null,
            ),
            FactRow(
              label: l.netForced,
              value: word(zt.forceTcpRelay, l.netActive, l.netInactive),
              valueColor: zt.forceTcpRelay ? links.relay.mark : null,
            ),
            FactRow(
              label: l.netPortMapping,
              value: word(zt.portMapping, l.netOn, l.netOff),
              valueColor: zt.portMapping == false ? links.relay.mark : null,
            ),
            FactRow(label: l.netMetrics, value: word(snap.metrics, l.netOn, l.netOff)),
          ],
        ),
      ],
    );
  }
}

class TypesSection extends StatelessWidget {
  const TypesSection({super.key, required this.types});
  final List<(DeviceType, int)> types;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final least = 148 * MediaQuery.textScalerOf(context).scale(1);
    const gap = 16.0;
    return BoxSection(
      title: l.netComposition,
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = ((box.maxWidth + gap) / (least + gap)).floor().clamp(1, 8);
          final width = (box.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: 8,
            children: [
              for (final (type, count) in types)
                SizedBox(
                  width: width,
                  child: Semantics(
                    container: true,
                    label: l.devicesOfType(type.name, count),
                    excludeSemantics: true,
                    child: Row(
                      spacing: 12,
                      children: [
                        Icon(deviceIcon(type), fill: 1),
                        Text(l.typeCount(type, count).$1, style: AppText.stat),
                        Expanded(child: Text(l.typeCount(type, count).$2, style: AppText.choice)),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class VersionsSection extends StatelessWidget {
  const VersionsSection({super.key, required this.versions, required this.nodes});

  /// the newest first
  final List<(String version, int count)> versions;

  /// how many there are in all, with or without a known version
  final int nodes;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final columns = ChartColumns(context, name: 64, value: 88);
    return BoxSection(
      title: l.netVersions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (version, count)) in versions.indexed)
            MergeSemantics(
              child: ChartRow(
                columns: columns,
                name: version,
                nameStyle: i == 0 ? AppText.label : AppText.body,
                track: RankBar(count / nodes),
                value: l.netDevicesCount(count),
              ),
            ),
        ],
      ),
    );
  }
}

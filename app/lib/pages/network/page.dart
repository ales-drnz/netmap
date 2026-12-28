// The network: who is online, whether what is configured reaches the hub, how
// the hub's service is, and how it all performs over time.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/words.dart';
import '../../theme/theme.dart';
import '../../widgets/banner.dart';
import '../../widgets/device_row.dart';
import '../../widgets/page_frame.dart';
import '../../widgets/page_loading.dart';
import '../../widgets/section.dart';
import '../../widgets/segmented_list.dart';
import 'availability.dart';
import 'chain.dart';
import 'figures.dart';
import 'latency.dart';
import 'overview.dart';
import 'traffic.dart';

class NetworkPage extends ConsumerWidget {
  const NetworkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L.of(context);
    final f = ref.watch(networkFiguresProvider);
    if (f == null) return PageLoading(title: l.navNetwork);
    final net = f.net, snap = net.snap, health = snap.health;
    final hubName = net.hub?.name ?? l.hub;
    // no local ZeroTier service: nothing to say about the hub or the chain
    final noLocal = health?.zt == null && health?.local == null;

    final types = f.types.isEmpty ? null : TypesSection(types: f.types);
    final versions = f.versions.isEmpty ? null : VersionsSection(versions: f.versions, nodes: snap.nodes.length);
    final people = f.people.isEmpty ? null : PeopleTrafficSection(people: f.people);
    final traffic = TrafficSection(traffic: f.traffic);

    return PageFrame(
      route: '/network',
      title: snap.networkName.isEmpty ? l.navNetwork : snap.networkName,
      pane: [NetworkHead(f)],
      content: [
        if (noLocal)
          Notice(title: l.netHubTitle(hubName), text: l.localReason(health?.localReason))
        else
          ChainSection(items: chainOf(snap.net, health?.local), hubName: hubName),
        if (!noLocal)
          _Pair(HubSection(snap: snap, hubName: hubName), _Column([?types, ?versions]))
        else
          _Pair(_Column([?types, ?versions]), traffic),
        if (f.latency.isNotEmpty || f.availability.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            child: SectionHeader(l.netPerf, style: AppText.section),
          ),
        if (f.latency.isNotEmpty) LatencySection(rows: f.latency, first: true),
        if (f.availability.isNotEmpty) AvailabilitySection(devices: f.availability, first: f.latency.isEmpty),
        if (!noLocal) _Pair(traffic, people) else ?people,
        if (f.relays.isNotEmpty) ...[
          SectionHeader(l.netRelays),
          SegmentedList(
            children: [
              for (final d in f.relays)
                DeviceRow(key: ValueKey(d.id), device: d, you: d.id == net.me?.id, onPressed: () => context.go('/devices/${d.id}')),
            ],
          ),
        ],
      ],
    );
  }
}

/// Two sections side by side in every window that is not a phone's, unless
/// the text is large.
class _Pair extends StatelessWidget {
  const _Pair(this.start, this.end);
  final Widget start;
  final Widget? end;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return TwoColumns(from: (WindowSize.mediumFrom - 2 * Gaps.pane) * scale, start: start, end: end ?? const SizedBox());
  }
}

class _Column extends StatelessWidget {
  const _Column(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
}

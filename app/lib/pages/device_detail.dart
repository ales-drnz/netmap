// A device: its link, owner and a few numbers (speed, last seen, availability
// over 24 hours), then the technical details (addresses, versions, paths,
// latency over time, packets, recent events), all shown at once.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/live.dart';
import '../data/model.dart';
import '../data/stats.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../theme/theme.dart';
import '../widgets/charts.dart';
import '../widgets/clock_text.dart';
import '../widgets/event_row.dart';
import '../widgets/fact_row.dart';
import '../widgets/icon_action.dart';
import '../widgets/link_shape.dart';
import '../widgets/section.dart';
import '../widgets/segmented_list.dart';
import '../widgets/shape_travel.dart';
import '../widgets/tag.dart';
import '../widgets/tone_block.dart';

/// Everything about the device [id], as wide as the place it is in and as tall
/// as its content: whoever shows it scrolls it. It takes its large cut from
/// its own width ([TwoColumns.wideFrom]), not from the window's.
class DeviceDetail extends ConsumerWidget {
  const DeviceDetail({super.key, required this.id, this.onClose});
  final String id;

  /// beside the map: a button in the header that gives the place back
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final net = ref.watch(networkProvider);
    final l = L.of(context);
    final d = net?.byId(id);
    if (net == null || d == null) return Text(l.devNone, style: AppText.section);
    final n = d.node;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Blocks(
          children: [
            _Header(device: d, you: net.me?.id == d.id, onClose: onClose),
            _Stats(d),
            if (n.beats.any((b) => b != null))
              ContentBox(
                child: AvailabilityStrip(
                  beats: n.beats,
                  semanticLabel: n.uptime == null ? l.dtAvailability : l.dtAvailPct(l.pct(n.uptime!)),
                ),
              ),
          ],
        ),
        TwoColumns(
          start: _History(device: d, net: net),
          end: _Technical(device: d, net: net),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.device, required this.you, this.onClose});
  final Device device;
  final bool you;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final d = device;
    final tone = context.links.of(d.status);
    return ToneBlock(
      color: tone.container,
      foreground: tone.onContainer,
      padding: const EdgeInsets.all(24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          ArrivingShape(deviceId: d.id, child: LinkShape.device(d, size: 88)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Semantics(container: true, header: true, child: Text(d.name, style: AppText.deviceName)),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    Text(l.status(d.status), style: AppText.title),
                    Text(l.dtOwner(d.ownerLabel, l.type(d.type).toLowerCase()), style: AppText.lead),
                    if (you) Tag(l.you, color: tone.onContainer, foreground: tone.container),
                  ],
                ),
              ],
            ),
          ),
          if (onClose != null) IconAction(icon: Symbols.close_rounded, tooltip: l.close, onPressed: onClose),
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats(this.device);
  final Device device;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final d = device;
    final n = d.node;
    Widget stat(String label, Widget value) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.small.copyWith(color: context.colors.onSurfaceVariant)),
        value,
      ],
    );
    final seen = n.lastSeen;
    return ContentBox(
      child: Wrap(
        spacing: 24,
        runSpacing: 16,
        children: [
          if (d.median != null) stat(l.dtSpeed, Text('${l.latencyMs(d.median!.round())} ${l.dtTypical}', style: AppText.stat)),
          stat(
            l.dtLastSeen,
            d.online || seen == null
                ? Text(d.online ? l.dtNow : l.neverSeen, style: AppText.stat)
                : ClockText((l, now) => l.ago(seen, now), style: AppText.stat),
          ),
          if (n.uptime != null) stat(l.dtAvailability, Text(l.pct(n.uptime!), style: AppText.stat)),
        ],
      ),
    );
  }
}

/// Latency, packets and events.
class _History extends StatelessWidget {
  const _History({required this.device, required this.net});
  final Device device;
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final n = device.node;
    final lat = n.latency30;
    final med = lat?.median ?? deviceMedian(n);
    final traffic = n.traffic;
    final events = net.snap.events.where((e) => e.id == n.id).take(6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (numbers(n.spark).isNotEmpty) ...[
          SectionHeader(l.dtLatency, trailing: lat?.p95 == null ? null : l.dtP95(lat!.p95!.round())),
          ContentBox(
            child: LatencyLine(
              samples: n.spark,
              median: deviceMedian(n),
              previous: lat?.prevMedian,
              semanticLabel: med == null ? l.dtLatency : '${l.dtLatency}, ${l.latencyMs(med.round())}',
            ),
          ),
        ],
        if (traffic != null) ...[
          SectionHeader(l.dtPackets),
          ContentBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.compact(traffic.packets), style: AppText.stat),
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(l.dtErrors(traffic.errors), style: AppText.body.copyWith(color: context.colors.onSurfaceVariant)),
                ),
                DailyBars(values: traffic.days, semanticLabel: l.dtPacketsTotal(l.compact(traffic.packets))),
              ],
            ),
          ),
        ],
        if (events.isNotEmpty) ...[
          SectionHeader(l.dtRecent),
          SegmentedList(children: [for (final e in events) EventRow(event: e, inDevice: true)]),
        ],
      ],
    );
  }
}

class _Technical extends StatelessWidget {
  const _Technical({required this.device, required this.net});
  final Device device;
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final n = device.node;
    final newest = newestVersion(net.snap.nodes);
    final labels = n.labels.map((x) => x.name).join(', ');
    final idle = n.idleSec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l.dtTechnical),
        SegmentedList(
          children: [
            for (final ip in n.ips) FactRow(label: l.dtAddress, value: ip, mono: true, copy: ip),
            FactRow(label: l.dtNodeId, value: n.id, mono: true, copy: n.id),
            if (n.version != null)
              FactRow(label: l.dtVersion, value: n.version!, note: newest == null || newest == n.version ? null : l.dtNewest(newest)),
            if (device.online && device.state != LinkState.online && device.state != LinkState.oneWay)
              FactRow(
                label: l.dtVia,
                value: switch (device.state) {
                  LinkState.atHome => l.dtViaLocal,
                  LinkState.relay => l.dtViaRelay,
                  _ => l.dtViaInternet,
                },
              ),
            if (n.paths != null) FactRow(label: l.dtPaths, value: l.dtPathsValue(n.paths!, n.pathsDead ?? 0, n.family ?? 4)),
            if (device.online && idle != null) FactRow(label: l.dtLastPacket, value: l.ago(net.now - (idle * 1000).round(), net.now)),
            if (n.since != null) FactRow(label: l.dtMemberFor, value: l.duration((net.now - n.since!) / 1000)),
            if (n.note != null || labels.isNotEmpty)
              FactRow(label: l.dtNote, value: n.note ?? labels, note: n.note == null || labels.isEmpty ? null : labels),
          ],
        ),
      ],
    );
  }
}

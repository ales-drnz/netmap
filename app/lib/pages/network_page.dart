// The network: how it is set up, whether the hub is healthy, whether what
// ZTNET configures actually reaches the hub, and how it performs over time.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart' hide Route;

import '../theme/theme.dart';
import '../data/api.dart';
import '../data/live.dart';
import '../data/model.dart';
import '../data/naming.dart';
import '../data/stats.dart';
import '../l10n/app_localizations.dart';
import '../l10n/words.dart';
import '../widgets/charts.dart';
import '../widgets/banner.dart';
import '../widgets/device_row.dart';
import '../widgets/fact_row.dart';
import '../widgets/link_shape.dart';
import '../widgets/number_hero.dart';
import '../widgets/page_frame.dart';
import '../widgets/page_loading.dart';
import '../widgets/pressable.dart';
import '../widgets/section.dart';
import '../widgets/segmented_list.dart';

class NetworkPage extends ConsumerWidget {
  const NetworkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final net = ref.watch(networkProvider);
    final l = L.of(context);
    if (net == null) return PageLoading(title: l.navNetwork);
    final snap = net.snap;
    final hubName = net.hub?.name ?? l.hub;
    final cfg = snap.net;
    // no local ZeroTier service: nothing to say about the hub or the chain
    final noLocal = snap.health?.zt == null && snap.health?.local == null;
    final relays = net.devices.where((d) => d.status == DeviceStatus.relay);
    final k = net.counts;

    return PageFrame(
      title: snap.networkName.isEmpty ? l.navNetwork : snap.networkName,
      pane: [
        Blocks(
          children: [
            NumberHero(value: k.online, outOf: k.active, label: l.netOnlineNow, note: k.inactive > 0 ? l.inactiveShort(k.inactive) : null),
            _Figures(net),
            SegmentedList(
              children: [
                FactRow(label: l.netId, value: snap.networkId, mono: true, copy: snap.networkId),
                if (cfg?.creationTime != null || cfg?.private != null)
                  FactRow(
                    label: cfg!.private == null ? '' : (cfg.private! ? l.netPrivate : l.netPublic),
                    value: cfg.creationTime == null ? '' : l.netCreated(l.date(cfg.creationTime!)),
                  ),
              ],
            ),
          ],
        ),
      ],
      content: [
        noLocal
            ? Notice(title: l.netHubTitle(hubName), text: l.localReason(snap.health?.localReason))
            : _Chain(snap: snap, hubName: hubName),
        TwoColumns(
          start: noLocal ? _Composition(net: net) : _Hub(net: net, hubName: hubName),
          end: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!noLocal) _Composition(net: net),
              _Versions(net: net),
            ],
          ),
        ),
        SectionHeader(l.netPerf, style: AppText.section),
        _LatencyByDevice(net: net),
        _AvailabilityGrid(net: net),
        TwoColumns(
          start: _Traffic(snap: snap),
          end: _TopUsers(net: net),
        ),
        if (relays.isNotEmpty) ...[
          SectionHeader(l.netRelays),
          SegmentedList(
            children: [
              for (final d in relays) DeviceRow(device: d, you: d.id == net.me?.id, onPressed: () => context.go('/devices/${d.id}')),
            ],
          ),
        ],
      ],
    );
  }
}

/// A heading and its box.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(title),
      ContentBox(child: child),
    ],
  );
}

/// The figures of the network, one per row.
class _Figures extends StatelessWidget {
  const _Figures(this.net);
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    // network-wide week comparison: median of recent medians vs previous ones,
    // over the devices that have both
    final both = net.snap.nodes.where((n) => n.latency30?.median != null && n.latency30?.prevMedian != null).toList();
    final recent = median(both.map((n) => n.latency30!.median!));
    final prev = median(both.map((n) => n.latency30!.prevMedian!));
    final drops = net.snap.events
        .where((e) => net.now - e.t <= dayMs && (e.kind == EventKind.netdrop || e.kind == EventKind.offline))
        .length;
    Widget row(String label, String value, [String? note]) => Segment(
      child: Row(
        spacing: Gaps.row,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label),
                if (note != null) Text(note, style: AppText.small.copyWith(color: context.colors.onSurfaceVariant)),
              ],
            ),
          ),
          Text(value, style: AppText.stat),
        ],
      ),
    );
    return SegmentedList(
      children: [
        if (net.typical != null)
          row(
            l.netTypical,
            l.latencyMs(net.typical!.round()),
            recent != null && prev != null && prev > 0
                ? l.netVsWeek('${recent >= prev ? '+' : '−'}${l.pct((recent / prev - 1).abs(), digits: 0)}')
                : null,
          ),
        if (net.availability != null) row(l.netAvailability, l.pct(net.availability!)),
        row(l.netOutages, '$drops'),
      ],
    );
  }
}

class _Hub extends StatelessWidget {
  const _Hub({required this.net, required this.hubName});
  final NetworkView net;
  final String hubName;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final zt = net.snap.health?.zt;
    final links = context.links;
    String flag(bool? v, String on, String off) => v == null ? l.netUnknown : (v ? on : off);
    if (zt == null) {
      return _Section(title: l.netHubTitle(hubName), child: Text(l.netNoLocal));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(l.netHubTitle(hubName)),
        SegmentedList(
          children: [
            FactRow(
              label: l.netService,
              value: zt.online ? l.netOnline : l.netNotOnline,
              valueColor: zt.online ? links.direct.mark : links.oneWay.mark,
            ),
            FactRow(label: l.dtVersion, value: l.netVersionPort(zt.version ?? '—', zt.port?.toString() ?? '—')),
            FactRow(
              label: l.netTcpFallback,
              value: flag(zt.tcpFallback, l.netActive, l.netInactive),
              valueColor: zt.tcpFallback ? links.relay.mark : null,
            ),
            FactRow(
              label: l.netForced,
              value: flag(zt.forceTcpRelay, l.netActive, l.netInactive),
              valueColor: zt.forceTcpRelay ? links.relay.mark : null,
            ),
            FactRow(
              label: l.netPortMapping,
              value: flag(zt.portMapping, l.netOn, l.netOff),
              valueColor: zt.portMapping == false ? links.relay.mark : null,
            ),
            FactRow(label: l.netMetrics, value: flag(net.snap.metrics, l.netOn, l.netOff)),
          ],
        ),
      ],
    );
  }
}

/// Configured (ZTNET) → received (the hub's ZeroTier) → applied (allowed on the hub).
class _Chain extends StatelessWidget {
  const _Chain({required this.snap, required this.hubName});
  final Snapshot snap;
  final String hubName;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    final cfg = snap.net;
    final local = snap.health?.local;

    final rows = <(String, String, String?, String?)>[];
    String list(Iterable<String> xs) => xs.isEmpty ? l.netNone : xs.join(', ');
    final dnsCfg = cfg?.dns == null ? l.netNone : [cfg!.dns!.domain, ...cfg.dns!.servers].whereType<String>().join(', ');
    final dnsRcv = local == null
        ? null
        : (local.dns == null ? l.netNotReceived : [local.dns!.domain, ...local.dns!.servers].whereType<String>().join(', '));
    rows.add((
      l.netDns,
      dnsCfg,
      dnsRcv,
      local == null ? null : (local.dns == null ? l.netNotApplied : (local.allowDNS == true ? l.netApplied(hubName) : l.netConsentOff)),
    ));
    for (final r in cfg?.routes ?? const <Route>[]) {
      final got = local?.routes.any((x) => x.target == r.target && x.via == r.via);
      final text = r.via == null ? r.target : '${r.target} → ${r.via}';
      rows.add((
        l.netRoutes,
        text,
        got == null ? null : (got ? text : l.netNotReceived),
        got == null ? null : (!got ? l.netNotApplied : (local!.allowManaged == false ? l.netConsentOff : l.netApplied(hubName))),
      ));
    }
    rows.add((
      l.netAddresses,
      list([for (final p in cfg?.pools ?? const <Pool>[]) '${p.start} – ${p.end}']),
      local == null ? null : (local.addresses.isEmpty ? l.netNotReceived : local.addresses.join(', ')),
      local == null
          ? null
          : (local.addresses.isEmpty ? l.netNotApplied : (local.allowManaged == false ? l.netConsentOff : l.netApplied(hubName))),
    ));

    final bad = context.links.oneWay.mark;
    Widget value(String label, String a, String? b) {
      // the hub's own address never equals the pool it comes from: that is
      // a fault only when none has arrived
      final fault = label != l.netAddresses || b == l.netNotReceived;
      final color = fault ? bad : c.onSurfaceVariant;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // RobotoMono has no arrow: the route's → comes from the text font
          Text(
            a,
            style: AppText.small.copyWith(fontFamily: fontMono, fontFamilyFallback: const ['RobotoFlex']),
          ),
          // what the hub received, only when it differs
          if (b != null && b != a)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (fault) ...[Icon(Symbols.cancel_rounded, size: 16, fill: 1, color: bad), const SizedBox(width: 4)],
                  Flexible(
                    child: Text(
                      b == l.netNotReceived ? b : l.netReceivedValue(b),
                      style: AppText.small.copyWith(color: color, fontFamily: b == l.netNotReceived ? null : fontMono),
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    Widget status(String? v) {
      if (v == null) return const SizedBox.shrink();
      final no = v != l.netApplied(hubName);
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(no ? Symbols.cancel_rounded : Symbols.check_circle_rounded, size: 18, fill: 1, color: no ? bad : context.links.direct.mark),
          const SizedBox(width: 4),
          Flexible(child: Text(v, style: AppText.small)),
        ],
      );
    }

    // a label only on the first of its run ("Routes" once for every route)
    String? labelAt(int i) => i > 0 && rows[i - 1].$1 == rows[i].$1 ? null : rows[i].$1;
    const pad = EdgeInsets.symmetric(vertical: 12, horizontal: 8);

    return _Section(
      title: l.netChain,
      child: local == null
          ? Text(l.netNoLocal)
          : WindowSize.of(context) == WindowSize.compact
          // phones: one block per item, the status under the value
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, (label, a, b, st)) in rows.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        if (labelAt(i) case final head?) Text(head, style: AppText.label),
                        value(label, a, b),
                        status(st),
                      ],
                    ),
                  ),
              ],
            )
          : Table(
              columnWidths: const {0: FixedColumnWidth(112), 1: FlexColumnWidth(), 2: IntrinsicColumnWidth()},
              defaultVerticalAlignment: TableCellVerticalAlignment.top,
              children: [
                for (final (i, (label, a, b, st)) in rows.indexed)
                  TableRow(
                    children: [
                      Padding(
                        padding: pad.copyWith(left: 0),
                        child: Text(labelAt(i) ?? '', style: AppText.label),
                      ),
                      Padding(padding: pad, child: value(label, a, b)),
                      Padding(padding: pad, child: status(st)),
                    ],
                  ),
              ],
            ),
    );
  }
}

class _LatencyByDevice extends StatelessWidget {
  const _LatencyByDevice({required this.net});
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    final rows = [
      for (final d in net.devices.where((d) => d.state.isDirect && d.median != null))
        (d, quantile(numbers(d.node.spark), .1) ?? d.median!, d.median!, quantile(numbers(d.node.spark), .9) ?? d.median!),
    ]..sort((a, b) => a.$3.compareTo(b.$3));
    if (rows.isEmpty) return const SizedBox.shrink();
    final hi = rows.map((r) => r.$4).reduce(math.max) * 1.1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _Section(
        title: l.netLatencyBy,
        child: Column(
          children: [
            for (final (d, lo, med, top) in rows.take(14))
              _LatencyRow(device: d, lo: lo, med: med, top: top, hi: hi, color: c.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _LatencyRow extends StatelessWidget {
  const _LatencyRow({required this.device, required this.lo, required this.med, required this.top, required this.hi, required this.color});
  final Device device;
  final double lo, med, top, hi;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final d = device;
    final trend = d.node.latency30?.trend;
    // slower than the week before: by how much, only when it is worth saying
    final worse = trend != null && trend >= 1.1 ? '+${l.pct(trend - 1, digits: 0)}' : null;
    return Pressable(
      corners: Corners.all(Corners.pressed),
      align: null,
      onPressed: () => context.go('/devices/${d.id}'),
      label: [d.name, l.latencyMs(med.round()), ?worse].join(', '),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(
          children: [
            SizedBox(
              width: 120,
              child: Text(d.name, overflow: TextOverflow.ellipsis, style: AppText.small),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SizedBox(
                  height: 14,
                  child: Stack(
                    children: [
                      Positioned(
                        left: box.maxWidth * lo / hi,
                        width: math.max(4, box.maxWidth * (top - lo) / hi),
                        top: 4,
                        height: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: context.links.of(d.status).mark.withValues(alpha: .3),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Positioned(
                        left: box.maxWidth * med / hi - 5,
                        top: 2,
                        child: LinkShape(status: d.status, size: 10),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 56,
              child: Text(
                l.latencyMs(med.round()),
                textAlign: TextAlign.end,
                style: AppText.tiny.copyWith(color: color),
              ),
            ),
            SizedBox(
              width: 48,
              child: Text(
                worse ?? '',
                textAlign: TextAlign.end,
                style: AppText.tiny.copyWith(color: context.links.oneWay.mark, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AvailabilityGrid extends StatelessWidget {
  const _AvailabilityGrid({required this.net});
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final rows = net.devices.where((d) => isActive(d.node, net.now, window: dayMs) && d.node.beats.any((b) => b != null)).toList()
      ..sort((a, b) => (a.node.uptime ?? 1).compareTo(b.node.uptime ?? 1));
    if (rows.isEmpty) return const SizedBox.shrink();
    Widget line(Widget name, Widget strip, Widget value) => Row(
      children: [
        SizedBox(width: 120, child: name),
        Expanded(child: strip),
        SizedBox(width: 56, child: value),
      ],
    );
    return _Section(
      title: l.dtAvailability,
      child: Column(
        children: [
          for (final d in rows.take(24))
            Semantics(
              label: '${d.name}: ${d.node.uptime == null ? '' : l.dtAvailPct(l.pct(d.node.uptime!))}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: line(
                  Text(d.name, overflow: TextOverflow.ellipsis, style: AppText.small),
                  AvailabilityStrip(beats: d.node.beats, height: 14, ends: false, semanticLabel: ''),
                  Text(d.node.uptime == null ? '' : l.pct(d.node.uptime!), textAlign: TextAlign.end, style: AppText.tiny),
                ),
              ),
            ),
          const SizedBox(height: 4),
          line(const SizedBox(), const AvailabilityEnds(), const SizedBox()),
        ],
      ),
    );
  }
}

class _Traffic extends StatelessWidget {
  const _Traffic({required this.snap});
  final Snapshot snap;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final b = snap.health?.bytes;
    if (b == null || b.days.isEmpty) {
      return _Section(title: l.netTraffic, child: Text(l.netMetricsOff));
    }
    final total = b.total.udp + b.total.tcp;
    final share = total == 0 ? 0.0 : b.total.tcp / total;
    return _Section(
      title: l.netTraffic,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.bytes(total), style: AppText.stat),
          DailyBars(
            values: [for (final d in b.days) d.udp],
            split: [for (final d in b.days) d.tcp],
            height: 96,
            semanticLabel: '${l.netTraffic}: ${l.bytes(total)}, ${l.netTcpShare(l.pct(share))}',
          ),
          ChartKey(
            items: [
              (color: context.colors.primary, text: 'UDP ${l.bytes(b.total.udp)}', dashed: false),
              (color: context.links.relay.mark, text: 'TCP ${l.bytes(b.total.tcp)}, ${l.netTcpShare(l.pct(share))}', dashed: false),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopUsers extends StatelessWidget {
  const _TopUsers({required this.net});
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final c = context.colors;
    final rows = [
      for (final p in net.people) (p.label, p.devices.fold<int>(0, (s, d) => s + (d.node.traffic?.packets ?? 0))),
    ].where((r) => r.$2 > 0).toList()..sort((a, b) => b.$2.compareTo(a.$2));
    final hi = rows.isEmpty ? 1 : rows.first.$2;
    return _Section(
      title: l.netTop,
      child: rows.isEmpty
          ? Text(l.netMetricsOff)
          : Column(
              children: [
                for (final (who, packets) in rows.take(8))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 90,
                          child: Text(who, overflow: TextOverflow.ellipsis, style: AppText.small),
                        ),
                        Expanded(
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: math.max(.02, packets / hi),
                            child: Container(
                              height: 12,
                              decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(2)),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 56,
                          child: Text(l.compact(packets), textAlign: TextAlign.end, style: AppText.tiny),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Versions extends StatelessWidget {
  const _Versions({required this.net});
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final vs = versionsInUse(net.snap.nodes);
    return _Section(
      title: l.netVersions,
      child: Column(
        children: [for (final (i, (v, n)) in vs.indexed) FactRow(label: v, value: l.netDevicesCount(n), strong: i == 0)],
      ),
    );
  }
}

class _Composition extends StatelessWidget {
  const _Composition({required this.net});
  final NetworkView net;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final byType = <DeviceType, int>{};
    for (final d in net.devices) {
      byType[d.type] = (byType[d.type] ?? 0) + 1;
    }
    final rows = byType.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return _Section(
      title: l.netComposition,
      child: Text([for (final e in rows) l.devicesOfType(e.key.name, e.value)].join(', '), style: AppText.body),
    );
  }
}

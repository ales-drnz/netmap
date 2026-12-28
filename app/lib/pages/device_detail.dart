// A device: its link, owner and a few numbers (speed, last seen, availability
// over 24 hours), then the technical details (addresses, versions, paths,
// latency over time, packets, recent events), all shown at once.
import 'dart:math' as math;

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
    final d = net == null ? null : net.byId(id) ?? _hub(net, l);
    if (net == null || d == null) return NoDevice(id);
    final n = d.node;
    final history = _history(context, d, net);
    final technical = _Technical(device: d, net: net);
    // large text needs the room of a large cut
    final from = TwoColumns.wideFrom * MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= from;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Blocks(
              children: [
                _Header(key: ValueKey(d.id), device: d, you: net.me?.id == d.id, wide: wide, onClose: onClose),
                _Figures(device: d, wide: wide, now: net.now),
                if (n.beats.any((b) => b != null))
                  ContentBox(
                    child: AvailabilityStrip(
                      beats: n.beats,
                      semanticLabel: n.uptime == null ? l.dtAvailability : l.dtAvailPct(l.pct(n.uptime!)),
                    ),
                  ),
              ],
            ),
            // nothing measured: no empty column
            if (history.isEmpty)
              technical
            else
              TwoColumns(
                from: from,
                start: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: history),
                end: technical,
              ),
          ],
        );
      },
    );
  }

  /// The hub is not one of the devices, but it has its own page. It belongs to
  /// nobody, and its latency from itself says nothing.
  Device? _hub(NetworkView net, L l) {
    final n = net.hub;
    if (n == null || n.id != id) return null;
    final d = toDevice(n, net.now);
    return Device(node: n, owner: d.owner, ownerLabel: l.hub, type: d.type, state: d.state, active: d.active);
  }
}

/// No device for these words, or for this id.
class NoDevice extends StatelessWidget {
  const NoDevice(this.what, {super.key});
  final String what;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(L.of(context).devNone, style: AppText.section),
          if (what.isNotEmpty) Text(what, style: AppText.monoBody.copyWith(color: context.dim)),
        ],
      ),
    ),
  );
}

/// The device in the colours of its link.
class _Header extends StatelessWidget {
  const _Header({super.key, required this.device, required this.you, required this.wide, this.onClose});
  final Device device;
  final bool you;
  final bool wide;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final d = device;
    final type = l.type(d.type);
    final shape = ArrivingShape(deviceId: d.id, child: LinkShape.device(d, size: 88));
    return SpringTo(
      value: context.links.of(d.status),
      spring: Motion.defaultEffects,
      lerp: ToneSet.lerp,
      builder: (context, tone, _) {
        final words = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text(d.name, style: wide ? AppText.deviceNameWide : AppText.deviceName),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.status(d.status), style: AppText.title),
                Text(d.node.hub ? l.hub : l.dtOwner(d.ownerLabel, type.toLowerCase()), style: AppText.lead),
                if (you) Tag(l.you, color: tone.onContainer, foreground: tone.container),
              ],
            ),
          ],
        );
        return Stack(
          children: [
            SizedBox(
              width: double.infinity,
              child: ToneBlock(
                color: tone.container,
                foreground: tone.onContainer,
                padding: EdgeInsets.all(wide ? 32 : 24),
                child: Semantics(
                  container: true,
                  header: true,
                  label: '${l.deviceLabel(d, you: you)}, $type',
                  excludeSemantics: true,
                  child: wide
                      ? Row(
                          spacing: 24,
                          children: [
                            shape,
                            Expanded(child: words),
                            // under the button
                            if (onClose != null) const SizedBox(width: 24),
                          ],
                        )
                      : Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [shape, words]),
                ),
              ),
            ),
            if (onClose != null)
              PositionedDirectional(
                top: 12,
                end: 12,
                child: IconAction(icon: Symbols.close_rounded, tooltip: l.close, foreground: tone.onContainer, onPressed: onClose),
              ),
          ],
        );
      },
    );
  }
}

/// Two or three numbers side by side, or one above the other where their words
/// would be cut (large text).
class _Figures extends StatelessWidget {
  const _Figures({required this.device, required this.wide, required this.now});
  final Device device;
  final bool wide;
  final int now;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final d = device;
    final uptime = d.node.uptime;
    final seen = d.online ? null : d.node.lastSeen;
    final figures = <({String label, String value, String? note, int? since})>[
      if (d.median != null) (label: l.dtSpeed, value: l.latencyMs(d.median!.round()), note: l.dtTypical, since: null),
      (
        label: l.dtLastSeen,
        value: d.online
            ? l.dtNow
            : seen == null
            ? l.neverSeen
            : l.ago(seen, now),
        note: null,
        since: seen,
      ),
      if (uptime != null) (label: l.dtAvailability, value: l.pct(uptime), note: null, since: null),
    ];
    final small = AppText.small.copyWith(height: 16 / 13, color: context.dim);
    final large = wide ? AppText.statWide : AppText.stat;
    final padding = wide ? const EdgeInsets.fromLTRB(24, 16, 24, 20) : const EdgeInsets.all(16);

    /// [labels]: the height of the tallest label beside this one, so that the
    /// numbers start on the same line
    Widget part(int i, Axis axis, {double labels = 0}) {
      final f = figures[i];
      return Semantics(
        container: true,
        child: ToneBlock(
          corners: segmentCorners(i, figures.length, axis: axis),
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: labels),
                child: Text(f.label, style: small),
              ),
              const SizedBox(height: 8),
              if (f.since case final t?) ClockText((l, now) => l.ago(t, now), style: large) else Text(f.value, style: large),
              if (f.note != null) Text(f.note!, style: small.copyWith(height: 20 / 13)),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final room = (box.maxWidth - Gaps.segment * (figures.length - 1)) / figures.length - padding.horizontal;
        final fits = figures.every(
          (f) => _measure(context, f.label, small).longestWord <= room && _measure(context, f.value, large).longestWord <= room,
        );
        final labels = figures.fold(0.0, (h, f) => math.max(h, _measure(context, f.label, small, room).height));
        return fits
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Gaps.segment,
                  children: [for (var i = 0; i < figures.length; i++) Expanded(child: part(i, Axis.horizontal, labels: labels))],
                ),
              )
            : Blocks(gap: Gaps.segment, children: [for (var i = 0; i < figures.length; i++) part(i, Axis.vertical)]);
      },
    );
  }

  /// [text] as it is drawn, in lines as long as [room]
  ({double longestWord, double height}) _measure(BuildContext context, String text, TextStyle style, [double room = double.infinity]) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, room));
    final size = (longestWord: painter.minIntrinsicWidth, height: painter.height);
    painter.dispose();
    return size;
  }
}

/// Latency, packets and events: the parts there is something to show in.
List<Widget> _history(BuildContext context, Device device, NetworkView net) {
  final l = L.of(context);
  final n = device.node;
  final lat = n.latency30;
  final median = deviceMedian(n);
  final traffic = n.traffic;
  final events = net.snap.events.where((e) => e.id == n.id).take(6);
  return [
    if (median != null && !n.hub) ...[
      SectionHeader(l.dtLatency, trailing: lat?.p95 == null ? null : l.dtP95(lat!.p95!.round())),
      ContentBox(
        child: LatencyLine(
          samples: n.spark,
          median: median,
          previous: lat?.prevMedian,
          semanticLabel: '${l.dtLatency}, ${l.latencyMs(median.round())}',
        ),
      ),
    ],
    if (traffic != null && traffic.packets > 0) ...[
      SectionHeader(l.dtPackets),
      ContentBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // the chart says it, with the word
            ExcludeSemantics(
              child: Text(l.compact(traffic.packets), style: AppText.stat.copyWith(height: 32 / 24)),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(l.dtErrors(traffic.errors), style: AppText.body.copyWith(color: context.dim)),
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
  ];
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
            if (n.paths != null) FactRow(label: l.dtPaths, value: l.paths(n.paths!, n.pathsDead, n.family)),
            if (device.online && idle != null)
              FactRow(
                label: l.dtLastPacket,
                value: idle < 90 ? l.agoSeconds(idle.round()) : l.ago(net.now - (idle * 1000).round(), net.now),
              ),
            if (n.since != null) FactRow(label: l.dtMemberFor, value: l.duration((net.now - n.since!) / 1000)),
            if (n.note != null || labels.isNotEmpty)
              FactRow(label: l.dtNote, value: n.note ?? labels, note: n.note == null || labels.isEmpty ? null : labels),
          ],
        ),
      ],
    );
  }
}

// What the Network page shows, worked out once per snapshot and not while the
// page is drawn: quantiles, sums, orders.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/api.dart';
import '../../data/live.dart';
import '../../data/model.dart';
import '../../data/naming.dart';
import '../../data/stats.dart';

/// The recent latency of a device: from the 10th to the 90th percentile.
typedef LatencyRange = ({Device device, double low, double median, double high});

/// The bytes of 30 days, oldest first.
typedef TrafficDays = ({num udp, num tcp, List<num> udpDays, List<num> tcpDays});

class NetworkFigures {
  NetworkFigures(this.net)
    : week = _week(net.snap.nodes),
      drops = net.snap.events.where((e) => net.now - e.t <= dayMs && (e.kind == EventKind.netdrop || e.kind == EventKind.offline)).length,
      latency = _latency(net.devices),
      availability = _availability(net),
      types = _types(net.devices),
      versions = versionsInUse(net.snap.nodes),
      people = _people(net.people),
      traffic = _traffic(net.snap.health?.bytes),
      relays = [
        for (final d in net.devices)
          if (d.status == DeviceStatus.relay) d,
      ];

  final NetworkView net;

  /// recent latency against the week before, as a change: -.06 = 6 % better
  final double? week;

  /// devices that went offline in the last 24 hours, alone or together
  final int drops;

  /// direct devices, the fastest first
  final List<LatencyRange> latency;

  /// devices seen in the last 24 hours, the least available first
  final List<Device> availability;
  final List<(DeviceType, int)> types;
  final List<(String version, int count)> versions;

  /// packets of 30 days, the most first
  final List<(String person, int packets)> people;

  /// null when metrics are off
  final TrafficDays? traffic;
  final List<Device> relays;

  static const maxLatency = 14, maxAvailability = 24, maxPeople = 8;

  /// the median of the recent medians against that of the previous ones, over
  /// the devices that have both
  static double? _week(List<NetNode> nodes) {
    final both = nodes.where((n) => n.latency30?.median != null && n.latency30?.prevMedian != null).toList();
    final recent = median(both.map((n) => n.latency30!.median!));
    final before = median(both.map((n) => n.latency30!.prevMedian!));
    return recent == null || before == null || before <= 0 ? null : recent / before - 1;
  }

  static List<LatencyRange> _latency(List<Device> devices) {
    final rows = <LatencyRange>[];
    for (final d in devices) {
      final m = d.median;
      if (!d.state.isDirect || m == null) continue;
      final samples = numbers(d.node.spark).toList();
      rows.add((device: d, low: quantile(samples, .1) ?? m, median: m, high: quantile(samples, .9) ?? m));
    }
    rows.sort((a, b) => a.median.compareTo(b.median));
    return rows.take(maxLatency).toList();
  }

  static List<Device> _availability(NetworkView net) {
    final rows = [
      for (final d in net.devices)
        if (isActive(d.node, net.now, window: dayMs) && d.node.beats.any((b) => b != null)) d,
    ]..sort((a, b) => (a.node.uptime ?? 1).compareTo(b.node.uptime ?? 1));
    return rows.take(maxAvailability).toList();
  }

  static List<(DeviceType, int)> _types(List<Device> devices) {
    final by = <DeviceType, int>{};
    for (final d in devices) {
      by[d.type] = (by[d.type] ?? 0) + 1;
    }
    return [for (final e in by.entries) (e.key, e.value)]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  static List<(String, int)> _people(List<Person> people) {
    final rows = [
      for (final p in people)
        if (p.devices.fold<int>(0, (sum, d) => sum + (d.node.traffic?.packets ?? 0)) case final sum when sum > 0) (p.label, sum),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    return rows.take(maxPeople).toList();
  }

  static TrafficDays? _traffic(NodeBytes? b) => b == null
      ? null
      : (udp: b.total.udp, tcp: b.total.tcp, udpDays: [for (final d in b.days) d.udp], tcpDays: [for (final d in b.days) d.tcp]);
}

final networkFiguresProvider = Provider<NetworkFigures?>((ref) {
  final net = ref.watch(networkProvider);
  return net == null ? null : NetworkFigures(net);
});

/// Where the axis of a chart from 0 to [top] has its marks: at most five, at
/// round values.
List<int> axisTicks(double top) {
  if (!top.isFinite || top <= 0) return const [0];
  for (var unit = 1; ; unit *= 100) {
    for (final n in const [1, 2, 5, 10, 25, 50]) {
      final step = n * unit;
      if (top / step <= 4) return [for (var i = 0; i <= math.max(0, (top / step).floor()); i++) i * step];
    }
  }
}

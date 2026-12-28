import 'package:flutter_test/flutter_test.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/data/stats.dart';
import 'package:netmap/data/status.dart';

import 'helpers.dart';

Problem? problem(Snapshot? s, {int? receivedAt, bool offline = false}) =>
    problemOf(snap: s, receivedAt: receivedAt ?? now - 2000, now: now, offline: offline);

void main() {
  group('problem', () {
    test('none before the first snapshot, unless the server does not answer', () {
      expect(problem(null, receivedAt: 0), isNull);
      expect(problem(null, receivedAt: 0, offline: true), isA<Stale>());
    });

    test('none when nothing is wrong, nor for a relay or a TCP fallback', () {
      expect(problem(snap()), isNull);
      const fallback = Health(zt: ZtStatus(online: true, tcpFallback: true, portMapping: true));
      expect(
        problem(
          snap(
            nodes: [node(relayed: true, link: Link.relay)],
            health: fallback,
          ),
        ),
        isNull,
      );
    });

    test('old data comes before devices that dropped together', () {
      final drop = NetEvent(t: now - 600000, kind: EventKind.netdrop, count: 3);
      expect((problem(snap(events: [drop]))! as NetDrop).count, 3);
      // an old netdrop does not count
      final old = NetEvent(t: now - 2 * hourMs, kind: EventKind.netdrop, count: 3);
      expect(problem(snap(events: [old])), isNull);

      final ztnet = problem(snap(events: [drop], error: 'ECONNREFUSED', updatedAt: now - 180000))! as Stale;
      expect(ztnet.ztnet, isTrue);
      expect(ztnet.since, now - 180000);

      expect(problem(snap(), offline: true), isA<Stale>());
      final late = problem(snap(), receivedAt: now - 120000)! as Stale;
      expect(late.ztnet, isFalse);
      expect(late.since, now - 120000);
    });
  });

  group('counts', () {
    test('inactive devices are on their own', () {
      final c = countsOf([
        node(),
        node(name: 'b', online: false, lastSeen: now - 3 * dayMs),
        node(name: 'c', online: false, lastSeen: now - 30 * dayMs),
        NetNode(id: 'd', name: 'd'),
      ], now);
      expect(c.active, 2);
      expect(c.online, 1);
      expect(c.of(DeviceStatus.offline), 1);
      expect(c.inactive, 2);
      expect(c.total, 4);
    });

    test('a device with no path information is online, not direct', () {
      final c = countsOf([node(link: null), node(name: 'b')], now);
      expect(c.online, 2);
      expect(c.of(DeviceStatus.online), 1);
      expect(c.of(DeviceStatus.direct), 1);
    });

    test('a device that gives no reply is online, and not direct', () {
      final c = countsOf([node(halfOpen: true), node(name: 'b')], now);
      expect(c.online, 2);
      expect(c.of(DeviceStatus.oneWay), 1);
      expect(c.of(DeviceStatus.direct), 1);
    });
  });

  group('stats', () {
    test('typical latency is the median of per-device medians', () {
      final nodes = [
        node(name: 'a', spark: [1, 1, 100]), // median 1
        node(name: 'b', spark: [null, 20, 20]), // median 20
        node(name: 'c', spark: [50, 50, 50]), // median 50
        node(name: 'd', spark: [500], relayed: true), // relayed: excluded
        node(name: 'e', spark: [500], hub: true), // hub: excluded
      ];
      expect(typicalLatency(nodes), 20);
      expect(typicalLatency(const []), isNull);
    });

    test('availability averages the devices active in the window, not only the online ones', () {
      final nodes = [
        node(name: 'a', uptime: 1),
        node(name: 'b', online: false, uptime: .5, lastSeen: now - hourMs),
        node(name: 'c', online: false, uptime: 0, lastSeen: now - 5 * dayMs),
      ];
      expect(availability(nodes, now), .75);
      expect(availability([node(uptime: null)], now), isNull);
    });

    test('active = online or seen within 7 days', () {
      expect(isActive(node(online: false, lastSeen: now - 6 * dayMs), now), isTrue);
      expect(isActive(node(online: false, lastSeen: now - 8 * dayMs), now), isFalse);
    });

    test('quantiles and steps', () {
      expect(quantile([1, 2, 3, 4], .95), 4);
      expect(median([3, 1, 2]), 2);
      expect(seqStep(null), -1);
      expect(seqStep(0), 0);
      expect(seqStep(.995), 5);
      expect(seqStep(.95), 4);
      expect(seqStep(.1), 1);
    });
  });
}

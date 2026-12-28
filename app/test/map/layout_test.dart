import 'dart:ui';

import 'package:flutter/painting.dart' show TextScaler;
import 'package:flutter_test/flutter_test.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/map/lanes.dart';
import 'package:netmap/map/map_parts.dart';

import '../data/helpers.dart';
import 'networks.dart';

/// names measured as the app draws them
final TextRoom text = NameRoom(TextScaler.noScaling).room;

/// the part of a window left for the map: see PageGeometry
Size areaOf(double width, double height) => Size(switch (width) {
  1080 => 648,
  1280 => 808,
  1440 => 968,
  _ => 1276, // 1920
}, height - 144);

MapLayout wide(List<Lane> lanes, double width, double height, {TextRoom? room}) => layoutWide(lanes, areaOf(width, height), room ?? text);

Map<DeviceStatus, LaneStep> stepsOf(MapLayout l) => {for (final b in l.lanes) b.lane.status: b.step};

/// a letters-only owner name (trailing digits would be ignored when grouping)
String who(int p) => p == 0 ? 'me' : String.fromCharCodes([for (var x = p; x > 0; x ~/= 26) 97 + x % 26]);

/// a network of [people] people with 1..7 devices each, in every state
List<Person> network(int people) {
  const types = ['pc', 'phone', 'laptop', 'tablet', 'tv', 'console', 'nas'];
  final devices = <Device>[];
  for (var p = 0; p < people; p++) {
    final n = p % 9 == 0 ? 7 : 1 + (p * 7) % 4;
    for (var d = 0; d < n; d++) {
      final k = (p + d) % 7;
      devices.add(
        toDevice(
          node(
            name: '${who(p)}x-${types[d]}',
            online: k != 5 && k != 6,
            relayed: k == 2,
            halfOpen: k == 3,
            link: k == 0 ? Link.lan : (k == 1 ? null : Link.wan),
            lastSeen: k == 6 ? now - 30 * 86400000 : now,
          ),
          now,
        ),
      );
    }
  }
  return groupPeople(devices, 'mex');
}

String meId(List<Person> people) => people.first.devices.first.id;

final Map<String, MapLayout Function(List<Lane>)> places = {
  'wide': (l) => wide(l, 1440, 900),
  'wide, dots smaller than theirs': (l) => wide(l, 1080, 700),
  'tablet': (l) => layoutNarrow(l, 720, text, phone: false),
  'phone': (l) => layoutNarrow(l, 358, text, phone: true),
  'phone, dots': (l) => layoutNarrow(l, 358, text, phone: true, dots: true),
};

void main() {
  for (final MapEntry(key: where, value: lay) in places.entries) {
    test('$where: each lane holds exactly its state\'s devices, in person order', () {
      final people = network(30);
      final l = lay(lanesOf(people, meId: meId(people)));
      final all = [for (final p in people) ...p.devices];
      expect(l.cells, hasLength(all.length));
      var lastBottom = double.negativeInfinity;
      for (final status in DeviceStatus.values) {
        final expected = [
          for (final d in all)
            if (d.status == status) d.id,
        ];
        final cells = l.cells.where((c) => c.device.status == status).toList();
        expect([for (final c in cells) c.device.id], expected, reason: '$status');
        final box = l.lanes.where((b) => b.lane.status == status).firstOrNull;
        // an empty lane is not drawn
        expect(box == null, expected.isEmpty);
        if (box == null) continue;
        // lanes are stacked: none reaches into another
        expect(box.rect.top, greaterThan(lastBottom));
        lastBottom = box.rect.bottom;
        for (final c in cells) {
          expect(box.body.inflate(.1).contains(c.rect.topLeft) && box.body.inflate(.1).contains(c.rect.bottomRight), isTrue);
        }
      }
    });

    test('$where: a person\'s devices sit together, on one row unless wider than a row', () {
      final people = network(40);
      final l = lay(lanesOf(people, meId: meId(people)));
      final order = [for (final c in l.cells) c.device.id];
      for (final p in people) {
        for (final box in l.lanes) {
          final mine = l.cells.where((c) => c.group.owner == p.key && c.device.status == box.lane.status).toList();
          if (mine.isEmpty) continue;
          // contiguous in reading order
          final at = [for (final c in mine) order.indexOf(c.device.id)];
          expect(at.last - at.first, mine.length - 1, reason: '${p.key} in lane ${box.lane.status}');
          final room = l.size.width - box.body.left - 2 * box.step.body.width;
          final perRow = ((room + .1) / mine.first.rect.width).floor();
          expect(mine.map((c) => c.rect.top).toSet(), hasLength((mine.length / perRow).ceil()), reason: '${p.key} broken across rows');
          // two or more are on their owner's band, one is not
          final band = l.bands.where((b) => b.status == box.lane.status && b.group.owner == p.key).firstOrNull;
          expect(band != null, mine.length >= 2);
        }
      }
    });

    test('$where: nothing overlaps, even with 200 devices, and it is fast', () {
      final people = network(90);
      expect(people.expand((p) => p.devices).length, greaterThanOrEqualTo(200));
      final lanes = lanesOf(people, meId: meId(people));
      final sw = Stopwatch()..start();
      final l = lay(lanes);
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(500));

      for (final (i, a) in l.cells.indexed) {
        for (final b in l.cells.skip(i + 1)) {
          expect(a.rect.deflate(.01).overlaps(b.rect.deflate(.01)), isFalse, reason: '${a.device.name} overlaps ${b.device.name}');
        }
        expect(a.rect.overlaps(l.hub), isFalse);
      }
      // an owner's band holds exactly their devices
      for (final b in l.bands) {
        for (final c in l.cells) {
          final theirs = c.group.owner == b.group.owner && c.device.status == b.status;
          final r = c.rect.deflate(.01);
          expect(theirs ? b.rect.contains(r.topLeft) && b.rect.contains(r.bottomRight) : !b.rect.overlaps(r), isTrue);
        }
      }
    });

    test('$where: deterministic, and in reading order', () {
      final a = lay(lanesOf(network(30))), b = lay(lanesOf(network(30)));
      expect([for (final c in a.cells) c.rect], [for (final c in b.cells) c.rect]);
      for (final (i, c) in a.cells.indexed.skip(1)) {
        final before = a.cells[i - 1].rect;
        expect(c.rect.top > before.top || (c.rect.left > before.left && c.rect.top > before.top - .1), isTrue);
      }
    });
  }

  test('your devices are marked as yours, on your band', () {
    final people = network(12);
    final l = wide(lanesOf(people, meId: meId(people)), 1440, 900);
    expect(l.bands.where((b) => b.group.mine), isNotEmpty);
    expect(l.bands.where((b) => b.group.mine).map((b) => b.group.owner).toSet(), {'mex'});
    expect(l.cells.where((c) => c.device.you).single.device.id, meId(people));
  });

  group('the step', () {
    test('13 devices: larger with the window', () {
      final lanes = lanesIn(smallNetwork());
      for (final (w, h, step) in [
        (1080.0, 800.0, LaneStep.d3),
        (1280.0, 800.0, LaneStep.d2),
        (1440.0, 900.0, LaneStep.d0),
        (1920.0, 1080.0, LaneStep.dx),
      ]) {
        expect(stepsOf(wide(lanes, w, h)).values.toSet(), {step}, reason: '$w');
      }
    });

    test('80 devices: names go where they matter least, Relay and No reply last', () {
      final lanes = lanesIn(bigNetwork());
      expect(lanes.fold(0, (n, l) => n + l.count), 78);
      Map<DeviceStatus, LaneStep> split(LaneStep named, LaneStep rest) => {
        for (final l in lanes) l.status: l.status == DeviceStatus.relay || l.status == DeviceStatus.oneWay ? named : rest,
      };
      expect(stepsOf(wide(lanes, 1440, 900)), split(LaneStep.d2, LaneStep.mini));
      expect(stepsOf(wide(lanes, 1280, 800)), split(LaneStep.d4, LaneStep.dots));
      expect(stepsOf(wide(lanes, 1080, 800)), split(LaneStep.dots, LaneStep.dots));
      expect(stepsOf(wide(lanes, 1920, 1080)), split(LaneStep.d4, LaneStep.d4));
      for (final (w, h) in [(1080.0, 800.0), (1280.0, 800.0), (1440.0, 900.0), (1920.0, 1080.0)]) {
        expect(homeScale(wide(lanes, w, h), areaOf(w, h)), 1);
      }
    });

    test('what does not fit even as dots has smaller dots, and lanes as large as ever', () {
      final lanes = lanesOf(network(90));
      for (final (w, h) in [(1080.0, 700.0), (1080.0, 800.0), (1280.0, 700.0)]) {
        final l = wide(lanes, w, h);
        expect(stepsOf(l).values.toSet(), {LaneStep.dots});
        expect(homeScale(l, areaOf(w, h)), 1, reason: '$w $h');
        expect(l.cells.first.scale, lessThan(1), reason: '$w $h');
        // still 12 px at least
        expect(l.cells.first.scale * LaneStep.dots.shape, greaterThan(12), reason: '$w $h');
        expect(l.cells.first.rect.width, moreOrLessEquals(l.cells.first.scale * LaneStep.dots.cell));
        expect(l.lanes.map((b) => b.head.width).toSet(), {136});
      }
      expect(wide(lanes, 1920, 1080).cells.first.scale, 1);
    });

    test('all of it is drawn smaller only where the lanes themselves are too tall', () {
      final people = network(120);
      final l = wide(lanesOf(people), 1080, 600);
      expect(stepsOf(l).values.toSet(), {LaneStep.dots});
      final area = areaOf(1080, 600), scale = homeScale(l, area);
      expect(scale, lessThan(1));
      expect(l.size.height * scale, moreOrLessEquals(area.height));
    });
  });

  test('free height is shared in equal parts, up to 56, and the rest is around the map', () {
    final lanes = lanesIn([
      for (final n in smallNetwork())
        if (n.name.startsWith('alice') || n.name == 'bob-phone') n,
    ]);
    final l = wide(lanes, 1440, 900);
    // relay and offline: a shape of 80, 8 + 4 + 19 + 6 around it, 16 of padding
    expect(l.lanes[1].rect.height, 80 + 37 + 16 + 56);
    expect(l.size.height, lessThan(areaOf(1440, 900).height));
  });

  test('a lane is as long as what it holds', () {
    final l = wide(lanesIn(smallNetwork()), 1440, 900);
    double length(DeviceStatus s) => l.lanes.firstWhere((b) => b.lane.status == s).body.width;
    expect(length(DeviceStatus.oneWay), 126 + 16);
    expect(length(DeviceStatus.relay), 2 * 126 + 4 + 16);
    expect(length(DeviceStatus.direct), 5 * 126 + 4 * 4 + 16);
  });

  test('a row is as tall as its longest name; four lines at most', () {
    final lanes = lanesIn([node(name: 'a-pc'), node(name: 'b-pc'), node(name: 'long-${'name-' * 40}pc')]);
    final l = layoutNarrow(lanes, 720, text, phone: false);
    expect(l.cells.map((c) => c.rect.height).toSet(), {8 + 48 + 4 + 4 * 16 + 6});
    expect([for (final c in l.cells) c.fullName], [true, true, false]);
  });

  test('text at 200 %: wider cells and heads, still inside the room', () {
    final large = NameRoom(const TextScaler.linear(2)).room;
    for (final nodes in [smallNetwork(), bigNetwork()]) {
      for (final (w, h) in [(1080.0, 800.0), (1440.0, 900.0), (1920.0, 1080.0)]) {
        final l = wide(lanesIn(nodes), w, h, room: large);
        final room = Offset.zero & l.size;
        for (final b in l.lanes) {
          expect(room.inflate(.1).expandToInclude(b.rect), room.inflate(.1));
          expect(b.head.width, greaterThan(136));
        }
      }
      for (final phone in [true, false]) {
        final l = layoutNarrow(lanesIn(nodes), phone ? 328 : 552, large, phone: phone);
        for (final b in l.lanes) {
          expect(b.rect.right, lessThanOrEqualTo(l.size.width + .1));
        }
      }
    }
  });

  test('no device, one device', () {
    final none = wide([], 1440, 900);
    expect(none.lanes, isEmpty);
    expect(none.size.height, greaterThan(hubSize));
    final one = wide(lanesIn([node(name: 'alice-phone')]), 1440, 900);
    expect(one.cells, hasLength(1));
    // its line is straight from the hub
    expect(one.lanes.single.start.dy, one.hub.center.dy);
  });

  test('the arrows: the nearest device that way', () {
    final l = wide(lanesIn(smallNetwork()), 1440, 900);
    String? go(String? from, double dx, double dy) => l.next(from, Offset(dx, dy))?.device.id;
    expect(go(null, 1, 0), 'alice-pc');
    expect(go('alice-pc', 1, 0), 'carol-workstation-rendering-studio');
    expect(go('alice-pc', 0, 1), 'alice-phone');
    expect(go('alice-phone', 0, 1), 'carol-pc');
    expect(go('alice-pc', -1, 0), isNull);
    expect(go('lab-pi', 0, 1), isNull);
  });

  test('what shows is the same after a poll that changes only numbers', () {
    MapContent content(double ms) => MapContent(
      hub: 'nas',
      lanes: lanesIn([node(name: 'alice-pc', latencyMs: ms), node(name: 'bob-pc', latencyMs: ms)]),
    );
    expect(content(10), content(99));
    expect(
      content(10) ==
          MapContent(
            hub: 'nas',
            lanes: lanesIn([node(name: 'alice-pc', relayed: true), node(name: 'bob-pc')]),
          ),
      isFalse,
    );
  });

  test('half way: a device moves by its shape, a lane changes size', () {
    final before = wide(lanesIn(smallNetwork()), 1440, 900);
    final after = wide(lanesIn(smallNetwork(set: {'alice-phone': DeviceStatus.direct})), 1440, 900);
    final half = after.lerpFrom(before, .5);
    Offset at(MapLayout l) => l.cell('alice-phone')!.shapeCentre;
    expect((at(half) - Offset.lerp(at(before), at(after), .5)!).distance, lessThan(.01));
    expect(half.lanes.first.body, Rect.lerp(before.lanes.first.body, after.lanes.first.body, .5));
    expect(after.lerpFrom(before, 1), same(after));
  });
}

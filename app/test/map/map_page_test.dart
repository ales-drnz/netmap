// The map on its page: what moves and what does not, the mouse, the keyboard,
// narrow windows, old data.
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/map/connectors.dart';
import 'package:netmap/map/lanes.dart';
import 'package:netmap/map/map_parts.dart';
import 'package:netmap/map/map_state.dart';
import 'package:netmap/map/map_view.dart';
import 'package:netmap/map/viewport.dart';
import 'package:netmap/pages/device_detail.dart';
import 'package:netmap/widgets/link_shape.dart';

import '../harness.dart';
import 'networks.dart';

const en = Locale('en');
const desktop = Size(1440, 900);
const phone = Size(390, 844);

LiveState live(List<NetNode> nodes, {int later = 0, bool offline = false}) => liveOf(nodes, now: fixtureNow + later, offline: offline);

ProviderContainer containerOf(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
void receive(WidgetTester t, LiveState s) => (containerOf(t).read(liveProvider.notifier) as FakeLive).state = s;

MapWorld world(WidgetTester t) => t.widget(find.byType(MapWorld));
Finder cell(String id) => find.byWidgetPredicate((w) => w is MapCell && w.box.device.id == id);
Finder shape(String id) => find.descendant(of: cell(id), matching: find.byType(LinkShape));
Connectors connectors(WidgetTester t) =>
    t.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is Connectors)).painter! as Connectors;

/// everything built again while [act] and one frame go by
Future<List<Widget>> rebuilt(WidgetTester t, void Function() act) async {
  final out = <Widget>[];
  debugOnRebuildDirtyWidget = (e, _) => out.add(e.widget);
  act();
  await t.pump();
  debugOnRebuildDirtyWidget = null;
  // (Riverpod's own scope, which builds nothing below it)
  return out..removeWhere((w) => '${w.runtimeType}'.endsWith('UncontrolledProviderScope'));
}

void still(WidgetTester t) {
  final f = t.platformDispatcher;
  f.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(f.clearAccessibilityFeaturesTestValue);
}

Future<void> keys(WidgetTester t, List<LogicalKeyboardKey> keys) async {
  for (final k in keys) {
    await t.sendKeyEvent(k);
    await t.pump();
  }
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 40 && t.binding.hasScheduledFrame; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

void focusMap(WidgetTester t) => Focus.of(t.element(find.byType(MapWorld))).requestFocus();

void main() {
  group('work', () {
    for (final (name, network) in [('13 devices', smallNetwork), ('80 devices', bigNetwork)]) {
      for (final size in [desktop, phone]) {
        testWidgets('a poll that changes nothing on the map lays out and builds nothing of it · $name · ${size.width}', (t) async {
          final now = fixtureNow;
          await pumpApp(
            t,
            size: size,
            locale: en,
            live: live(network(now: now)),
          );
          final before = world(t).layout;
          final built = await rebuilt(
            t,
            () => receive(
              t,
              live([
                for (final n in network(now: now))
                  NetNode(
                    id: n.id,
                    name: n.name,
                    ips: n.ips,
                    online: n.online,
                    relayed: n.relayed,
                    halfOpen: n.halfOpen,
                    link: n.link,
                    lastSeen: n.lastSeen! + 20000,
                    hub: n.hub,
                    latencyMs: 99,
                    spark: const [70, 80, 99],
                    uptime: .5,
                  ),
              ], later: 20000),
            ),
          );
          expect(containerOf(t).read(networkProvider)!.devices.first.node.latencyMs, 99);
          expect(world(t).layout, same(before));
          expect(
            built.where(
              (w) => w is MapView || w is NarrowMap || w is MapWorld || w is MapCell || w is LaneHead || w is LinkShape && w.size < 56,
            ),
            isEmpty,
          );
          expect(t.binding.hasScheduledFrame, isFalse);
        });
      }

      testWidgets('a second goes by: nothing is built again · $name', (t) async {
        await pumpApp(
          t,
          size: desktop,
          locale: en,
          live: live(network(now: fixtureNow)),
        );
        final built = await rebuilt(t, () => (containerOf(t).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 1000));
        expect(built, isEmpty);
        expect(t.binding.hasScheduledFrame, isFalse);
      });
    }

    testWidgets('moving the map builds none of its parts', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(bigNetwork(now: fixtureNow)),
      );
      final v = t.widget<MapView>(find.byType(MapView)).viewport;
      final built = await rebuilt(t, () => v.zoomBy(1.2));
      expect(v.moved, isTrue);
      expect(built.whereType<MapCell>(), isEmpty);
      expect(built.whereType<MapWorld>(), isEmpty);
    });
  });

  group('motion', () {
    testWidgets('a device that changes lane travels, and everything comes to rest', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      final from = t.getCenter(shape('alice-phone'));
      final state = t.state(cell('alice-phone'));
      final lane = t.getRect(find.byType(LaneBody).first);
      receive(t, live(smallNetwork(now: fixtureNow, set: {'alice-phone': DeviceStatus.direct}), later: 20000));
      await t.pump();
      // it starts from where it was, and is the same widget: its shape morphs
      expect((t.getCenter(shape('alice-phone')) - from).distance, lessThan(1));
      expect(t.getRect(find.byType(LaneBody).first), lane);
      expect(t.state(cell('alice-phone')), same(state));
      await t.pump(const Duration(milliseconds: 80));
      final half = t.getCenter(shape('alice-phone'));
      expect((half - from).distance, greaterThan(5));
      await settle(t);
      expect(t.binding.hasScheduledFrame, isFalse);
      final end = t.getCenter(shape('alice-phone'));
      expect(end.dy, lessThan(half.dy));
      expect(world(t).layout.cell('alice-phone')!.device.status, DeviceStatus.direct);
      expect(t.takeException(), isNull);
    });

    testWidgets('reduced motion: it is there in the same frame', (t) async {
      still(t);
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      receive(t, live(smallNetwork(now: fixtureNow, set: {'alice-phone': DeviceStatus.direct}), later: 20000));
      await t.pump();
      final at = t.getCenter(shape('alice-phone'));
      expect(t.binding.hasScheduledFrame, isFalse);
      await t.pump(const Duration(seconds: 1));
      expect(t.getCenter(shape('alice-phone')), at);
    });

    testWidgets('a new window size is not a motion', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      t.view.physicalSize = const Size(1920, 1080);
      await t.pump();
      final at = t.getCenter(shape('alice-pc'));
      await t.pump(const Duration(milliseconds: 100));
      expect(t.getCenter(shape('alice-pc')), at);
    });

    testWidgets('lanes that come and go, in 80 devices, never overflow', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(bigNetwork(now: fixtureNow)),
      );
      for (final nodes in [smallNetwork, bigNetwork]) {
        receive(t, live(nodes(now: fixtureNow, set: {'lab-pi': DeviceStatus.online, 'carol-pc': DeviceStatus.direct}), later: 20000));
        await t.pump();
        await settle(t);
        expect(t.takeException(), isNull);
        expect(t.binding.hasScheduledFrame, isFalse);
      }
    });

    testWidgets('opening a device: its shape travels to the header, the map stays', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      final at = t.getRect(shape('bob-phone'));
      await t.tap(shape('bob-phone'));
      await t.pump();
      expect(find.byType(DeviceDetail), findsOneWidget);
      // drawn over everything, still where it was
      final flying = find.byWidgetPredicate((w) => w is LinkShape && w.size == 88);
      expect(flying, findsWidgets);
      expect(
        [for (final e in flying.evaluate()) t.getTopLeft(find.byElementPredicate((x) => x == e))].any((o) => (o - at.topLeft).distance < 2),
        isTrue,
      );
      await settle(t);
      expect(t.binding.hasScheduledFrame, isFalse);
      expect(t.getRect(shape('bob-phone')), at);
      expect(find.text('Hi Alice'), findsNothing);
    });
  });

  group('wide', () {
    testWidgets('zoom by buttons, up to its limits; the legend only while moved', (t) async {
      final sem = t.ensureSemantics();
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      final width = t.getRect(shape('alice-pc')).width;
      expect(find.bySemanticsLabel('Legend'), findsNothing);
      expect(find.bySemanticsLabel('Direct: 5'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('Zoom in'));
      await t.pump();
      expect(t.getRect(shape('alice-pc')).width, moreOrLessEquals(width * 1.3));
      expect(find.bySemanticsLabel('Legend'), findsOneWidget);
      for (var i = 0; i < 8; i++) {
        await t.tap(find.bySemanticsLabel('Zoom in'));
        await t.pump();
      }
      expect(t.getRect(shape('alice-pc')).width, moreOrLessEquals(width * MapViewport.maxScale));
      await t.tap(find.bySemanticsLabel('Show everything'));
      await t.pump();
      expect(t.getRect(shape('alice-pc')).width, width);
      expect(find.bySemanticsLabel('Legend'), findsNothing);
      sem.dispose();
    });

    testWidgets('the wheel zooms at the pointer, a drag moves; neither opens a device', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      final at = t.getCenter(shape('bob-phone'));
      final mouse = TestPointer(1, PointerDeviceKind.mouse)..hover(at);
      await t.sendEventToBinding(mouse.scroll(const Offset(0, -200)));
      await t.pump();
      expect((t.getCenter(shape('bob-phone')) - at).distance, lessThan(.1));
      expect(t.getRect(shape('bob-phone')).width, greaterThan(64));
      await t.dragFrom(at, const Offset(-120, 40), kind: PointerDeviceKind.mouse);
      await t.pump();
      expect((t.getCenter(shape('bob-phone')) - at - const Offset(-120, 40)).distance, lessThan(5));
      expect(find.byType(DeviceDetail), findsNothing);
      await settle(t);
      expect(t.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('by keyboard: arrows, Enter, Escape, + - 0', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      final c = containerOf(t);
      focusMap(t);
      await t.pump();
      await keys(t, [LogicalKeyboardKey.arrowRight, LogicalKeyboardKey.arrowRight]);
      expect(c.read(selectedDeviceProvider), 'carol-workstation-rendering-studio');
      // the arrows only move: nothing opens before Enter
      expect(find.byType(DeviceDetail), findsNothing);
      await keys(t, [LogicalKeyboardKey.enter]);
      expect(c.read(openDeviceProvider), 'carol-workstation-rendering-studio');
      expect(find.byType(DeviceDetail), findsOneWidget);
      await keys(t, [LogicalKeyboardKey.escape]);
      expect(find.byType(DeviceDetail), findsNothing);
      // the place is kept
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'carol-workstation-rendering-studio');
      final width = t.getRect(shape('alice-pc')).width;
      await keys(t, [LogicalKeyboardKey.equal]);
      expect(t.getRect(shape('alice-pc')).width, greaterThan(width));
      await keys(t, [LogicalKeyboardKey.minus, LogicalKeyboardKey.minus]);
      expect(t.getRect(shape('alice-pc')).width, lessThan(width));
      await keys(t, [LogicalKeyboardKey.digit0]);
      expect(t.getRect(shape('alice-pc')).width, width);
    });

    testWidgets('the keys of the browser are left to it: Ctrl, Cmd or Alt with + - 0 and the arrows', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      final c = containerOf(t);
      final v = t.widget<MapView>(find.byType(MapView)).viewport;
      focusMap(t);
      await t.pump();
      await keys(t, [LogicalKeyboardKey.arrowRight]);
      final at = c.read(selectedDeviceProvider);
      for (final held in [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.metaLeft, LogicalKeyboardKey.altLeft]) {
        await t.sendKeyDownEvent(held);
        for (final k in [
          LogicalKeyboardKey.equal,
          LogicalKeyboardKey.numpadAdd,
          LogicalKeyboardKey.minus,
          LogicalKeyboardKey.digit0,
          LogicalKeyboardKey.arrowLeft,
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.arrowDown,
        ]) {
          expect(await t.sendKeyEvent(k), isFalse, reason: '${held.keyLabel} ${k.keyLabel}');
        }
        await t.sendKeyUpEvent(held);
        await t.pump();
        expect(v.moved, isFalse);
        expect(c.read(selectedDeviceProvider), at);
      }
      // "+" is Shift and "=" on many keyboards
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      expect(await t.sendKeyEvent(LogicalKeyboardKey.add, physicalKey: PhysicalKeyboardKey.equal), isTrue);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(v.moved, isTrue);
      await t.pump();
    });

    testWidgets('the words of the lanes and of the hub are never drawn under 12 px, also with 200 devices', (t) async {
      final nodes = bigSnapshot(extra: 80).nodes;
      expect(nodes.length, greaterThan(200));
      for (final size in [const Size(1280, 800), const Size(1080, 800), const Size(1440, 900), const Size(1920, 1080)]) {
        for (final locale in [en, const Locale('it')]) {
          await t.pumpWidget(const SizedBox());
          await pumpApp(
            t,
            size: size,
            locale: locale,
            live: LiveState(snap: bigSnapshot(extra: 80), me: fixtureMe, receivedAt: fixtureNow - 3000),
          );
          double drawn(Element e) {
            final text = e.renderObject! as RenderParagraph;
            return text.text.style!.fontSize! * text.getTransformTo(null).entry(0, 0);
          }

          final words = find.descendant(
            of: find.byWidgetPredicate((w) => w is LaneHead || w.key == const ValueKey('hub name')),
            matching: find.byType(RichText),
          );
          expect(words, findsAtLeast(10));
          for (final e in words.evaluate()) {
            final text = (e.widget as RichText).text.toPlainText();
            // (the icons are drawn as text too)
            if (text.length == 1 && text.codeUnitAt(0) > 0xe000) continue;
            expect(drawn(e), greaterThanOrEqualTo(12), reason: '$size $locale $text');
          }
          // and all of it is in the window
          final area = Rect.fromLTRB(0, 119.9, size.width, size.height - 23.9);
          for (final r in find.byType(MapCell).evaluate().map((e) => t.getRect(find.byElementPredicate((x) => x == e)))) {
            expect(area.contains(r.topLeft) && area.contains(r.bottomRight), isTrue, reason: '$size $r');
          }
        }
      }
    });

    testWidgets('Escape from inside the open device closes it and goes back to the map', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      await t.tap(shape('bob-phone'));
      await settle(t);
      final close = find.descendant(of: find.byType(DeviceDetail), matching: find.bySemanticsLabel('Close'));
      Focus.of(t.element(find.descendant(of: close, matching: find.byType(Icon)).first)).requestFocus();
      await t.pump();
      await keys(t, [LogicalKeyboardKey.escape]);
      expect(find.byType(DeviceDetail), findsNothing);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'bob-phone');
    });

    testWidgets('the arrows bring a device out of sight back into the window', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      focusMap(t);
      await t.pump();
      await keys(t, [for (var i = 0; i < 5; i++) LogicalKeyboardKey.equal]);
      await keys(t, [for (var i = 0; i < 6; i++) LogicalKeyboardKey.arrowDown]);
      final id = containerOf(t).read(selectedDeviceProvider)!;
      final r = t.getRect(cell(id));
      expect(r.top >= 119 && r.bottom <= 877 && r.left >= 447, isTrue, reason: '$id $r');
    });

    testWidgets('a device that leaves the network while it is open', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(smallNetwork(now: fixtureNow)),
      );
      await t.tap(shape('bob-phone'));
      await settle(t);
      receive(
        t,
        live([
          for (final n in smallNetwork(now: fixtureNow))
            if (n.name != 'bob-phone') n,
        ], later: 20000),
      );
      await t.pump();
      expect(find.byType(DeviceDetail), findsNothing);
      expect(find.text('Hi Alice'), findsOneWidget);
    });

    testWidgets('a name that is not drawn shows on hover and on keyboard focus', (t) async {
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(bigNetwork(now: fixtureNow)),
      );
      expect(world(t).layout.cell('greta-pc')!.step, LaneStep.mini);
      expect(find.text('greta-pc'), findsNothing);
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(t.getCenter(cell('greta-pc')));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('greta-pc'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await settle(t);
      await t.pump(const Duration(seconds: 1));
      await settle(t);
      expect(find.text('greta-pc'), findsNothing);
      focusMap(t);
      await t.pump();
      await keys(t, [LogicalKeyboardKey.arrowRight]);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text(containerOf(t).read(selectedDeviceProvider)!), findsOneWidget);
      // a drawn name needs none
      expect(find.ancestor(of: shape('alice-phone'), matching: find.byWidgetPredicate((w) => w is Tooltip)), findsNothing);
      await mouse.removePointer();
    });

    testWidgets('each device is one node, read lane by lane', (t) async {
      final sem = t.ensureSemantics();
      await pumpApp(
        t,
        size: desktop,
        locale: en,
        live: live(bigNetwork(now: fixtureNow)),
      );
      final read = [for (final n in t.semantics.simulatedAccessibilityTraversal()) n.getSemanticsData().label];
      final cells = world(t).layout.cells;
      expect(read.where((l) => l.startsWith('alice-phone,')), hasLength(1));
      final at = [for (final c in cells) read.indexWhere((l) => l.startsWith('${c.device.name}, '))];
      expect(at, everyElement(isNonNegative));
      expect(at, [...at]..sort());
      expect(read.indexOf('Through a relay: 8'), at[45] - 1);
      sem.dispose();
    });
  });

  group('narrow', () {
    testWidgets('the page scrolls; no pinch, no pan, no zoom bar; a button shows all as dots', (t) async {
      for (final size in [phone, const Size(768, 1024)]) {
        await pumpApp(
          t,
          size: size,
          locale: en,
          live: live(bigNetwork(now: fixtureNow)),
        );
        expect(find.byType(ZoomBar), findsNothing);
        final width = t.getRect(shape('alice-pc')).width;
        await t.dragFrom(size.center(Offset.zero), const Offset(0, -300));
        await settle(t);
        expect(t.getRect(shape('alice-pc')).width, width);
        await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
        await settle(t);
        final tall = world(t).layout.size.height;
        await t.ensureVisible(find.bySemanticsLabel('Show everything'));
        await t.pump();
        await t.tap(find.bySemanticsLabel('Show everything'));
        await t.pump();
        await settle(t);
        expect(world(t).layout.size.height, lessThan(tall / 1.5));
        expect(find.text('alice-pc'), findsNothing);
        expect(t.getRect(shape('alice-pc')).width, 28);
        expect(t.getSize(cell('alice-pc')), const Size(48, 48));
        expect(t.takeException(), isNull);
        containerOf(t).read(showDotsProvider.notifier).toggle();
      }
    });
  });

  testWidgets('narrow: back from a device finds the map where it was', (t) async {
    for (final size in [phone, const Size(768, 1024)]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(
        t,
        size: size,
        locale: en,
        live: live(bigNetwork(now: fixtureNow)),
      );
      ScrollPosition position() => t.state<ScrollableState>(find.byType(Scrollable).first).position;
      await t.drag(find.byType(ListView), const Offset(0, -500));
      await t.pump(const Duration(seconds: 1));
      final at = position().pixels;
      expect(at, greaterThan(300));
      await t.tapAt(t.getCenter(shape(world(t).layout.cells.firstWhere((c) => t.getCenter(shape(c.device.id)).dy > 300).device.id)));
      await settle(t);
      expect(find.byType(DeviceDetail), findsOneWidget);
      expect(position().pixels, 0);
      await browserAt(t, '/');
      expect(find.byType(NarrowMap), findsOneWidget);
      expect(position().pixels, at);
    }
  });

  testWidgets('old data: dashed lines, and the banner', (t) async {
    await pumpApp(
      t,
      size: desktop,
      locale: en,
      live: live(smallNetwork(now: fixtureNow)),
    );
    expect(connectors(t).dashed, isFalse);
    receive(t, live(smallNetwork(now: fixtureNow), offline: true));
    await t.pump();
    expect(connectors(t).dashed, isTrue);
    expect(find.text("Netmap isn't answering"), findsOneWidget);
  });

  testWidgets('no device, one device, 80 devices, long names, large text, both languages: nothing overflows', (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final networks = [
      [
        for (final n in smallNetwork(now: fixtureNow))
          if (n.hub) n,
      ],
      [
        for (final n in smallNetwork(now: fixtureNow))
          if (n.hub || n.name == 'alice-phone') n,
      ],
      bigNetwork(now: fixtureNow, set: {'x${'verylongname' * 6}': DeviceStatus.relay}),
    ];
    for (final size in [desktop, const Size(1080, 600), const Size(600, 900), const Size(320, 700)]) {
      for (final scale in [1.0, 2.0]) {
        for (final locale in [en, const Locale('it')]) {
          for (final nodes in networks) {
            t.platformDispatcher.textScaleFactorTestValue = scale;
            await pumpApp(t, size: size, locale: locale, live: live(nodes));
            expect(t.takeException(), isNull, reason: '$size $scale $locale ${nodes.length}');
          }
        }
      }
    }
  });
}

// What can be touched: the states of Pressable and the parts built on it.
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/theme/theme.dart';
import 'package:netmap/widgets/connected_group.dart';
import 'package:netmap/widgets/filter_tiles.dart';
import 'package:netmap/widgets/icon_action.dart';
import 'package:netmap/widgets/nav_toolbar.dart';
import 'package:netmap/widgets/pressable.dart';
import 'package:netmap/widgets/segmented_list.dart';

import 'host.dart';

/// what a [Pressable] paints behind its content
RenderBox surface(WidgetTester t, [Finder? of]) =>
    t.renderObject<RenderBox>(find.descendant(of: of ?? find.byType(Pressable), matching: find.byType(CustomPaint)).first);

RRect rounded(double w, double h, double r) => RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, h), Radius.circular(r));

/// a pointer's new place is known one frame later, and a spring starts after
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 4; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
  await t.pump(const Duration(milliseconds: 800));
  await t.pump();
}

void main() {
  group('Pressable', () {
    Widget button({VoidCallback? onPressed, bool focusable = false}) => Pressable(
      onPressed: onPressed,
      color: const Color(0xFFFFFFFF),
      foreground: const Color(0xFF000000),
      pressedCorners: Corners.all(12),
      focusableWhenDisabled: focusable,
      label: 'Go',
      child: const Icon(Symbols.add_rounded),
    );

    testWidgets('hover and press: a veil, and the corners of a press', (t) async {
      await host(t, button(onPressed: () {}), width: null);
      expect(surface(t), paints..rrect(rrect: rounded(48, 48, 24), color: const Color(0xFFFFFFFF)));

      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(700, 700));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(t.getCenter(find.byType(Pressable)));
      await t.pump();
      await settle(t);
      final hover = Color.alphaBlend(const Color(0xFF000000).withValues(alpha: .08), const Color(0xFFFFFFFF));
      expect(surface(t), paints..rrect(rrect: rounded(48, 48, 24), color: hover));

      await mouse.down(t.getCenter(find.byType(Pressable)));
      await t.pump(const Duration(milliseconds: 120));
      await settle(t);
      final press = Color.alphaBlend(const Color(0xFF000000).withValues(alpha: .12), const Color(0xFFFFFFFF));
      expect(surface(t), paints..rrect(rrect: rounded(48, 48, 12), color: press));
      await mouse.up();
      await t.pump();
      await settle(t);
      expect(surface(t), paints..rrect(rrect: rounded(48, 48, 24), color: hover));
      expect(t.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('the keyboard: a ring outside, Enter and Space press', (t) async {
      var pressed = 0;
      await host(t, button(onPressed: () => pressed++), width: null);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      // 3 wide, 2 outside: its middle is 3.5 from the edge
      expect(
        surface(t),
        paints
          ..rrect()
          ..rrect(rrect: rounded(48, 48, 24).inflate(3.5), strokeWidth: 3, style: PaintingStyle.stroke),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.sendKeyEvent(LogicalKeyboardKey.space);
      expect(pressed, 2);
    });

    testWidgets('a tap with the finger draws no ring', (t) async {
      await host(t, button(onPressed: () {}), width: null);
      await t.tap(find.byType(Pressable));
      await t.pump();
      expect(
        surface(t),
        isNot(
          paints
            ..rrect()
            ..rrect(),
        ),
      );
    });

    testWidgets('disabled: paler, not pressed, no focus unless asked', (t) async {
      final sem = t.ensureSemantics();
      await host(t, button(), width: null);
      expect(t.widget<Opacity>(find.descendant(of: find.byType(Pressable), matching: find.byType(Opacity))).opacity, .38);
      expect(
        t.getSemantics(find.bySemanticsLabel('Go')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false, hasTapAction: false),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(
        surface(t),
        isNot(
          paints
            ..rrect()
            ..rrect(),
        ),
      );

      await host(t, button(focusable: true), width: null);
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      expect(
        surface(t),
        paints
          ..rrect()
          ..rrect(strokeWidth: 3),
      );
      sem.dispose();
    });

    testWidgets('one node for a screen reader, which can press it', (t) async {
      final sem = t.ensureSemantics();
      var pressed = 0;
      await host(t, button(onPressed: () => pressed++), width: null);
      expect(
        t.getSemantics(find.bySemanticsLabel('Go')),
        isSemantics(isButton: true, isEnabled: true, isFocusable: true, hasTapAction: true),
      );
      t.semantics.tap(find.semantics.byLabel('Go'));
      expect(pressed, 1);
      sem.dispose();
    });

    testWidgets('reduced motion: the pressed look in the same frame', (t) async {
      await host(t, button(onPressed: () {}), width: null, reduced: true);
      final g = await t.startGesture(t.getCenter(find.byType(Pressable)));
      await t.pump(const Duration(milliseconds: 120));
      await t.pump();
      expect(surface(t), paints..rrect(rrect: rounded(48, 48, 12)));
      expect(t.binding.hasScheduledFrame, isFalse);
      await g.up();
      await t.pump();
    });
  });

  group('ConnectedGroup', () {
    const items = [('system', 'System'), ('light', 'Light'), ('dark', 'Dark')];
    testWidgets('one choice: said, and changed by a tap', (t) async {
      final sem = t.ensureSemantics();
      String? got;
      await host(t, ConnectedGroup(items: items, value: 'light', onChanged: (v) => got = v, label: 'Theme'));
      expect(t.getSemantics(find.bySemanticsLabel('Light')).flagsCollection.isSelected, Tristate.isTrue);
      expect(t.getSemantics(find.bySemanticsLabel('Dark')).flagsCollection.isSelected, Tristate.isFalse);
      await t.tap(find.text('Dark'));
      expect(got, 'dark');
      // side by side, as wide as its place
      expect(t.getTopLeft(find.byType(Pressable).first).dx, 24);
      expect(t.getTopRight(find.byType(Pressable).last).dx, moreOrLessEquals(424));
      sem.dispose();
    });

    testWidgets('large text: one above the other', (t) async {
      await host(t, ConnectedGroup(items: items, value: 'light', onChanged: (_) {}), width: 200, textScale: 2);
      expect(t.takeException(), isNull);
      expect(t.getTopLeft(find.text('Dark')).dy, greaterThan(t.getBottomLeft(find.text('Light')).dy));
    });
  });

  group('FilterTiles', () {
    List<FilterTile<String>> items({int n = 5}) => [
      (value: 'all', word: 'All', count: 9, status: null),
      (value: 'direct', word: 'Direct', count: 4, status: DeviceStatus.direct),
      (value: 'relay', word: 'Through a relay', count: 5, status: DeviceStatus.relay),
      (value: 'none', word: 'No reply', count: 0, status: DeviceStatus.oneWay),
      (value: 'off', word: 'Offline', count: 2, status: DeviceStatus.offline),
    ].take(n).toList();

    testWidgets('three columns; a count of 0 cannot be chosen', (t) async {
      final sem = t.ensureSemantics();
      final got = <String>[];
      await host(t, FilterTiles(items: items(), value: 'all', onChanged: got.add));
      expect(t.getTopLeft(find.text('Offline')).dy, greaterThan(t.getTopLeft(find.text('All')).dy));
      expect(t.getTopLeft(find.text('No reply')).dx, t.getTopLeft(find.text('All')).dx);
      await t.tap(find.text('No reply'));
      await t.tap(find.text('Direct'));
      expect(got, ['direct']);
      expect(t.getSemantics(find.bySemanticsLabel('All, 9')).flagsCollection.isSelected, Tristate.isTrue);
      expect(t.getSemantics(find.bySemanticsLabel('No reply, 0')), isSemantics(isEnabled: false));
      sem.dispose();
    });

    testWidgets('no hole: four are two by two, the last row is always full', (t) async {
      for (final (n, first) in [(4, 2), (5, 3)]) {
        await host(
          t,
          FilterTiles(
            items: items(n: n),
            value: 'all',
            onChanged: (_) {},
          ),
        );
        final tiles = [for (var i = 0; i < n; i++) t.getRect(find.byType(Pressable).at(i))];
        expect(tiles.where((r) => r.top == tiles.first.top), hasLength(first));
        expect(tiles.last.right, tiles[first - 1].right);
      }
    });

    testWidgets('one row in a medium window', (t) async {
      await host(
        t,
        FilterTiles(items: items(), value: 'all', onChanged: (_) {}),
        size: const Size(820, 900),
        width: 772,
      );
      expect({for (final e in find.byType(Pressable).evaluate()) t.getTopLeft(find.byWidget(e.widget)).dy}, hasLength(1));
    });

    testWidgets('large text: fewer columns, nothing cut', (t) async {
      await host(
        t,
        FilterTiles(items: items(), value: 'all', onChanged: (_) {}),
        width: 358,
        textScale: 2,
        size: const Size(390, 844),
      );
      expect(t.takeException(), isNull);
      expect(t.getTopLeft(find.byType(Pressable).at(1)).dy, greaterThan(t.getTopLeft(find.byType(Pressable).first).dy));
    });
  });

  group('SegmentedList', () {
    testWidgets('a chosen row is said, a plain one is not a button', (t) async {
      final sem = t.ensureSemantics();
      await host(
        t,
        SegmentedList(
          children: [
            Segment(selected: true, onPressed: () {}, child: const Text('one')),
            Segment(onPressed: () {}, child: const Text('two')),
            const Segment(child: Text('three')),
          ],
        ),
      );
      expect(t.getSemantics(find.text('one')), isSemantics(isButton: true, isSelected: true));
      expect(t.getSemantics(find.text('two')), isSemantics(isButton: true, isSelected: false));
      expect(t.getSemantics(find.text('three')), isSemantics(isButton: false));
      expect(t.getTopLeft(find.byType(Segment).at(1)).dy - t.getBottomLeft(find.byType(Segment).first).dy, 2);
      for (final e in find.byType(Segment).evaluate()) {
        expect(e.size!.height, greaterThanOrEqualTo(56));
      }
      sem.dispose();
    });

    testWidgets('the ring is drawn over the next row', (t) async {
      await host(
        t,
        SegmentedList(
          children: [
            Segment(onPressed: () {}, child: const Text('one')),
            Segment(onPressed: () {}, child: const Text('two')),
          ],
        ),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      await settle(t);
      expect(
        t.renderObject<RenderBox>(find.descendant(of: find.byType(FocusRingLayer), matching: find.byType(CustomPaint)).first),
        paints
          ..rrect()
          ..rrect()
          ..rrect(strokeWidth: 3, style: PaintingStyle.stroke),
      );
    });
  });

  group('CopyButton', () {
    testWidgets('a check for two seconds, and a toast', (t) async {
      final sem = t.ensureSemantics();
      final copied = <Object?>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (m) async {
        if (m.method == 'Clipboard.setData') copied.add((m.arguments as Map)['text']);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      await host(t, const CopyButton(text: '10.0.0.1'), width: null);
      await t.tap(find.bySemanticsLabel('Copy 10.0.0.1'));
      await t.pump();
      await t.pump();
      expect(copied, ['10.0.0.1']);
      expect(find.byIcon(Symbols.check_rounded), findsOneWidget);
      expect(find.text('Copied: 10.0.0.1'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(find.byIcon(Symbols.content_copy_rounded), findsOneWidget);
      sem.dispose();
    });
  });

  group('NavToolbar', () {
    Widget bar({int selected = 0, ValueChanged<int>? onSelected}) => NavToolbar(
      destinations: const [
        (icon: Symbols.hub_rounded, label: 'Map', badge: 0, badgeLabel: null),
        (icon: Symbols.devices_rounded, label: 'Devices', badge: 0, badgeLabel: null),
        (icon: Symbols.history_rounded, label: 'Activity', badge: 2, badgeLabel: 'Waiting'),
        (icon: Symbols.lan_rounded, label: 'Network', badge: 0, badgeLabel: null),
      ],
      selected: selected,
      onSelected: onSelected ?? (_) {},
      menuOpen: false,
      onMenu: () {},
    );

    testWidgets('wide: 64 high, 48 px items, the badge is read out', (t) async {
      final sem = t.ensureSemantics();
      await host(t, bar(), width: null);
      expect(t.getSize(find.byType(NavToolbar)).height, 64);
      for (final e in find.byType(Pressable).evaluate()) {
        expect(e.size!.height, 48);
        expect(e.size!.width, greaterThanOrEqualTo(48));
      }
      expect(find.bySemanticsLabel('Activity, Waiting: 2'), findsOneWidget);
      expect(find.text('More'), findsNothing);
      sem.dispose();
    });

    testWidgets('narrow: every icon has its word, at any text size', (t) async {
      for (final scale in [1.0, 2.0]) {
        await host(t, bar(), size: const Size(360, 700), width: 312, textScale: scale);
        expect(t.takeException(), isNull, reason: 'text x$scale');
        expect(t.getSize(find.byType(NavToolbar)).height, 72);
        for (final word in ['Map', 'Devices', 'Activity', 'Network', 'More']) {
          expect(find.text(word), findsOneWidget);
        }
      }
    });
  });
}

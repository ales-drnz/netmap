import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/app/menu_panel.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/pages/activity_page.dart';
import 'package:netmap/widgets/connected_group.dart';
import 'package:netmap/widgets/nav_toolbar.dart';

import 'harness.dart';

void main() {
  noFlash();
  menu();
  testWidgets('wide: the toolbar names every section', (t) async {
    await pumpApp(t);
    expect(find.text('Mappa'), findsOneWidget);
    expect(find.bySemanticsLabel('Dispositivi'), findsOneWidget);
    expect(find.bySemanticsLabel('Navigazione principale'), findsOneWidget);
  });

  testWidgets('navigating changes the selected item', (t) async {
    await pumpApp(t, locale: const Locale('en'));
    final sem = t.ensureSemantics();
    await t.tap(find.bySemanticsLabel('Devices'));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Search by name, person or address'), findsOneWidget);
    Finder inBar(String label) => find.descendant(of: find.byType(NavToolbar), matching: find.bySemanticsLabel(label));
    expect(t.getSemantics(inBar('Devices')).flagsCollection.isSelected, Tristate.isTrue);
    expect(t.getSemantics(inBar('Map')).flagsCollection.isSelected, Tristate.isFalse);
    sem.dispose();
  });

  testWidgets('phone: the toolbar moves to the bottom', (t) async {
    await pumpApp(t, size: const Size(390, 844));
    final y = t.getCenter(find.bySemanticsLabel('Navigazione principale')).dy;
    expect(y, greaterThan(700));
  });
}

void menu() {
  testWidgets('the menu: theme and language one tap away', (t) async {
    for (final size in [const Size(1280, 800), const Size(390, 844)]) {
      await pumpApp(t, size: size, locale: const Locale('en'));
      await t.tap(find.bySemanticsLabel('More'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      final panel = find.byType(MenuPanel);
      expect(panel, findsOneWidget);
      for (final text in ['System', 'Light', 'Dark', 'Browser language', 'Italiano', 'English']) {
        expect(find.descendant(of: panel, matching: find.text(text)), findsOneWidget);
      }
      expect(find.byType(ConnectedGroup<ThemeMode>), findsOneWidget);
      // it does not cover the toolbar
      expect(t.getRect(panel).overlaps(t.getRect(find.byType(NavToolbar))), isFalse);
      // a tap outside closes it, and does nothing else
      await t.tapAt(const Offset(5, 400));
      await t.pump();
      expect(panel, findsNothing);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(t.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('the browser goes back while the menu is open: the menu closes', (t) async {
    await pumpApp(t, locale: const Locale('en'));
    await t.tap(find.bySemanticsLabel('Network'));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.bySemanticsLabel('More'));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(MenuPanel), findsOneWidget);
    await browserAt(t, '/');
    expect(find.text('Hi Alice'), findsOneWidget);
    expect(find.byType(MenuPanel), findsNothing);
    // new data is no reason to close it
    await t.tap(find.bySemanticsLabel('More'));
    await t.pump(const Duration(seconds: 1));
    final live = ProviderScope.containerOf(t.element(find.byType(NavToolbar))).read(liveProvider.notifier) as FakeLive;
    live.state = live.state.copyWith(offline: true);
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(MenuPanel), findsOneWidget);
  });

  testWidgets('the menu by keyboard: Escape gives the focus back', (t) async {
    await pumpApp(t, locale: const Locale('en'));
    String? focused() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<Semantics>()?.properties.label;
    for (var i = 0; i < 20 && focused() != 'More'; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
    }
    expect(focused(), 'More');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    await t.pump();
    expect(find.byType(MenuPanel), findsOneWidget);
    final inside = find.byType(MenuPanel).evaluate().single;
    expect(FocusManager.instance.primaryFocus!.context!.findAncestorWidgetOfExactType<MenuPanel>(), inside.widget);
    await t.sendKeyEvent(LogicalKeyboardKey.escape);
    await t.pump();
    expect(find.byType(MenuPanel), findsNothing);
    expect(focused(), 'More');
  });

  testWidgets('a second passes: the page is not drawn again', (t) async {
    await pumpApp(t, location: '/activity');
    final before = t.widget(find.byType(NavToolbar));
    final page = find.byType(ActivityPage).evaluate().single;
    (ProviderScope.containerOf(page).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 1000);
    await t.pump();
    expect(t.widget(find.byType(NavToolbar)), same(before));
  });
}

void noFlash() {
  testWidgets('changing page never shows the previous one, not even for a frame', (t) async {
    await pumpApp(t, locale: const Locale('en'));
    final old = t.getRect(find.text('Hi Alice')).inflate(8);
    Future<List<int>> sample() async => (await t.runAsync(() async {
      final image = await captureImage(find.byType(MaterialApp).evaluate().single);
      final data = (await image.toByteData())!;
      return [
        for (var y = old.top.ceil(); y < old.bottom.floor(); y += 2)
          for (var x = old.left.ceil(); x < old.right.floor(); x += 2) data.getUint32((y * image.width + x) * 4),
      ];
    }))!;
    final before = await sample();
    await t.tap(find.descendant(of: find.byType(NavToolbar), matching: find.bySemanticsLabel('Devices')));
    await t.pump(); // the route changes
    await t.pump(const Duration(milliseconds: 16)); // the new page's first frame
    final after = await sample();
    // where the old greeting was, (almost) nothing of the old page is left:
    // the new page replaces it on its first frame
    final same = [for (var i = 0; i < before.length; i++) before[i] == after[i]].where((x) => x).length;
    expect(same / before.length, lessThan(.1));
  });
}

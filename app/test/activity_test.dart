import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/data/stats.dart';
import 'package:netmap/widgets/event_row.dart';
import 'package:netmap/widgets/filter_tiles.dart';
import 'package:netmap/widgets/number_hero.dart';

import 'harness.dart';
import 'page_checks.dart';

const en = Locale('en');

LiveState withEvents(List<NetEvent> events, {List<Pending> pending = const []}) {
  final s = fixtureSnapshot;
  return LiveState(
    snap: Snapshot(
      updatedAt: s.updatedAt,
      networkId: s.networkId,
      networkName: s.networkName,
      nodes: s.nodes,
      events: events,
      pending: pending,
    ),
    me: fixtureMe,
    receivedAt: fixtureNow - 3000,
  );
}

Finder tile(String word) => find.descendant(of: find.byType(FilterTiles<EventFilter?>), matching: find.text(word));

void main() {
  testWidgets('activity: requests waiting first, once, filter by kind', (t) async {
    final sem = t.ensureSemantics();
    await pumpApp(t, location: '/activity');
    expect(find.bySemanticsLabel('In attesa: 2'), findsOneWidget);
    expect(find.text('guest-laptop'), findsOneWidget);
    // the waiting requests are not repeated as events; the revoked one says so
    expect(find.textContaining('guest-laptop'), findsOneWidget);
    expect(find.textContaining('old-laptop'), findsOneWidget);
    expect(find.textContaining('revocato'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(FilterTiles<EventFilter?>), matching: find.text('Latenza alta')));
    await t.pump();
    expect(find.textContaining('Latenza alta su'), findsWidgets);
    expect(find.textContaining('è andato offline'), findsNothing);
    expect(find.bySemanticsLabel('In attesa: 2'), findsNothing);
    sem.dispose();
  });

  testWidgets('activity: who dropped together is said, not behind a button', (t) async {
    await pumpApp(t, location: '/activity');
    await t.scrollUntilVisible(find.text('bob-tablet, carol2-pc, lab-pi'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('activity: days are headings, beside their events where there is room', (t) async {
    final sem = t.ensureSemantics();
    for (final (width, beside) in [(1440.0, true), (768.0, true), (390.0, false)]) {
      await openApp(t, '/activity', size: Size(width, 2000));
      for (final day in ['Today', 'Yesterday']) {
        expect(t.getSemantics(find.text(day)).flagsCollection.isHeader, isTrue);
      }
      final day = t.getRect(find.text('Today')), row = t.getRect(find.byType(EventRow).first);
      expect(day.right <= row.left, beside);
      expect(day.bottom <= row.top, !beside);
      // the filters: on the left of the events only from 1080
      expect(t.getRect(tile('All')).right < day.left, width >= 1080);
    }
    sem.dispose();
  });

  testWidgets('activity: no word of a date is cut', (t) async {
    final week = [
      for (var i = 0; i < 9; i++) NetEvent(t: fixtureNow - i * dayMs, kind: EventKind.online, id: '0000000005', name: 'bob-phone'),
    ];
    for (final locale in [en, const Locale('it')]) {
      await openApp(t, '/activity', size: const Size(1440, 2400), locale: locale, live: withEvents(week));
      expect(find.byType(EventRow), findsNWidgets(9));
      expect(find.textContaining(RegExp('Wednesday|mercoledì')), findsWidgets);
      for (final e in find.descendant(of: find.byType(ListView), matching: find.byType(RichText)).evaluate()) {
        final text = e.renderObject! as RenderParagraph;
        expect(
          text.getMinIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(text.constraints.maxWidth + .01),
          reason: text.text.toPlainText(),
        );
      }
    }
  });

  testWidgets('activity: nobody waits, no number', (t) async {
    await openApp(t, '/activity', live: withEvents(fixtureSnapshot.events));
    expect(find.byType(NumberHero), findsNothing);
    // the requests are events now
    expect(find.textContaining('guest-laptop'), findsOneWidget);
  });

  testWidgets('activity: nothing yet, and nothing of a kind', (t) async {
    await openApp(t, '/activity', live: withEvents(const []));
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    final one = [NetEvent(t: fixtureNow - 1000, kind: EventKind.offline, id: 'x', name: 'gone-pc')];
    await openApp(t, '/activity?f=path', live: withEvents(one));
    expect(find.text('Nothing of this kind'), findsOneWidget);
    // a device that is no longer there cannot be opened
    await t.tap(tile('All'));
    await t.pump();
    expect(t.widget<EventRow>(find.byType(EventRow)).onPressed, isNull);
  });

  testWidgets('activity: back from a device finds the filter and the place', (t) async {
    final steps = addresses(t);
    await openApp(t, '/activity', size: const Size(390, 600));
    steps.clear();
    await t.tap(tile('Link changes'));
    await t.pump();
    await t.tap(tile('Offline'));
    await t.pump();
    // each takes the place of the one before: back does not walk through them
    expect(steps, [('/activity?f=path', true), ('/activity?f=off', true)]);
    ScrollPosition position() => t.state<ScrollableState>(find.byType(Scrollable).first).position;
    await t.drag(find.byType(ListView), const Offset(0, -140));
    await t.pump(const Duration(seconds: 1));
    final at = position().pixels, rows = find.byType(EventRow).evaluate().length;
    expect(at, greaterThan(0));
    await t.tap(find.byWidgetPredicate((w) => w is EventRow && w.onPressed != null).first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Node ID'), findsOneWidget);
    expect(position().pixels, 0);
    await browserAt(t, '/activity?f=off');
    expect(t.widget<FilterTiles<EventFilter?>>(find.byType(FilterTiles<EventFilter?>)).value, EventFilter.off);
    expect(find.byType(EventRow), findsNWidgets(rows));
    expect(position().pixels, at);
    // from the toolbar the page starts from its beginning, with everything
    await t.tap(find.bySemanticsLabel(RegExp('^Devices')).last);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.bySemanticsLabel(RegExp('^Activity')).last);
    await t.pump(const Duration(seconds: 1));
    expect(position().pixels, 0);
    expect(t.widget<FilterTiles<EventFilter?>>(find.byType(FilterTiles<EventFilter?>)).value, isNull);
  });

  testWidgets('activity: still at rest', (t) async {
    await pumpApp(t, location: '/activity');
    await expectStill(t);
  });

  testWidgets('activity: with reduced motion a filter is chosen in one frame', (t) async {
    reducedMotion(t);
    await openApp(t, '/activity');
    await t.tap(tile('Offline'));
    await t.pump();
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
    expect(find.byType(EventRow), findsNWidgets(4));
  });

  testWidgets('activity: days that are not in view are not built', (t) async {
    final events = [
      for (var i = 0; i < 40; i++) NetEvent(t: fixtureNow - i * dayMs, kind: EventKind.online, id: '0000000005', name: 'bob-phone'),
    ];
    await openApp(t, '/activity', live: withEvents(events));
    expect(find.byType(EventRow, skipOffstage: false).evaluate().length, lessThan(20));
  });

  testWidgets('activity: at twice the text size every width holds, in both languages', (t) async {
    textScale(t, 2);
    for (final width in [390.0, 600.0, 768.0, 1080.0, 1440.0]) {
      for (final locale in [en, const Locale('it')]) {
        await openApp(t, '/activity', size: Size(width, 3000), locale: locale);
        expect(t.takeException(), isNull, reason: '$width $locale');
        // the time is written once
        expect(find.text(locale == en ? '2 min ago' : '2 min fa'), findsOneWidget);
      }
    }
  });

  testWidgets('activity: by keyboard, a filter and then a device', (t) async {
    await openApp(t, '/activity');
    await tabTo(t, 'High latency, 2');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    expect(find.byType(EventRow), findsNWidgets(2));
    await tabUntil(t, () => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<EventRow>() != null);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Node ID'), findsOneWidget);
  });
}

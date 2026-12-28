// What is read: rows, charts, the clock's texts, the banner, loading, motion.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/l10n/words.dart';
import 'package:netmap/theme/theme.dart';
import 'package:netmap/widgets/banner.dart';
import 'package:netmap/widgets/charts.dart';
import 'package:netmap/widgets/clock_text.dart';
import 'package:netmap/widgets/device_row.dart';
import 'package:netmap/widgets/event_row.dart';
import 'package:netmap/widgets/fact_row.dart';
import 'package:netmap/widgets/icon_action.dart';
import 'package:netmap/widgets/link_shape.dart';
import 'package:netmap/widgets/number_hero.dart';
import 'package:netmap/widgets/page_loading.dart';
import 'package:netmap/widgets/segmented_list.dart';
import 'package:netmap/widgets/shape_travel.dart';

import '../harness.dart';
import 'host.dart';

Device device(String name) => toDevice(fixtureSnapshot.nodes.firstWhere((n) => n.name == name), fixtureNow);

void main() {
  testWidgets('LinkShape: the size asked for, silent, and it changes shape on a spring', (t) async {
    final sem = t.ensureSemantics();
    Widget shape(DeviceStatus s) => LinkShape(status: s, size: 44, icon: Icons.add, you: true);
    await host(t, shape(DeviceStatus.direct), width: null);
    expect(t.getSize(find.byType(LinkShape)), const Size(44, 44));
    // nothing moves at the first draw
    expect(t.binding.hasScheduledFrame, isFalse);
    await host(t, shape(DeviceStatus.oneWay), width: null);
    expect(t.binding.hasScheduledFrame, isTrue);
    await t.pump(const Duration(seconds: 1));
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
    await host(t, shape(DeviceStatus.relay), width: null, reduced: true);
    expect(t.binding.hasScheduledFrame, isFalse);
    sem.dispose();
  });

  testWidgets('ClockText is drawn again only when its words change', (t) async {
    final from = fixtureNow - 5 * 60000;
    await host(t, ClockText((l, now) => l.ago(from, now)));
    final text = find.text('5 min ago');
    expect(text, findsOneWidget);
    final before = t.widget(text);
    final clock = containerOf(t).read(clockProvider.notifier) as FixedClock;
    await t.pump();
    for (var s = 1; s <= 10; s++) {
      clock.at(fixtureNow + s * 1000);
      await t.pump();
    }
    expect(t.widget(text), same(before));
    clock.at(fixtureNow + 60000);
    await t.pump();
    expect(find.text('6 min ago'), findsOneWidget);
  });

  group('DeviceRow', () {
    testWidgets('name, state, address; the whole row opens it', (t) async {
      final sem = t.ensureSemantics();
      var opened = 0;
      await host(
        t,
        SegmentedList(
          children: [DeviceRow(device: device('alice-phone'), you: true, onPressed: () => opened++)],
        ),
      );
      for (final text in ['alice-phone', 'You', 'Through a relay', '10.147.17.4']) {
        expect(find.text(text), findsOneWidget);
      }
      await t.tap(find.text('10.147.17.4'));
      expect(opened, 1);
      expect(t.getSemantics(find.text('alice-phone')), isSemantics(isButton: true, hasTapAction: true));
      sem.dispose();
    });

    testWidgets('large text on a phone: nothing is cut', (t) async {
      final rows = [
        for (final n in fixtureSnapshot.nodes.where((n) => !n.hub)) DeviceRow(device: toDevice(n, fixtureNow), you: true, onPressed: () {}),
      ];
      await host(t, SegmentedList(children: rows), size: const Size(360, 700), width: 312, textScale: 2);
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('FactRow: a button only where the value can be copied', (t) async {
    await host(
      t,
      const SegmentedList(
        children: [
          FactRow(label: 'Address', value: '10.0.0.1', mono: true, copy: '10.0.0.1'),
          FactRow(label: 'Version', value: '1.14.2', note: 'newest: 1.16.0'),
        ],
      ),
    );
    expect(find.byType(CopyButton), findsOneWidget);
    for (final e in find.byType(FactRow).evaluate()) {
      expect(e.size!.height, greaterThanOrEqualTo(48));
    }
    await host(
      t,
      const SegmentedList(
        children: [FactRow(label: 'ZeroTier address', value: '10.147.17.104', mono: true, copy: 'x')],
      ),
      width: 312,
      textScale: 2,
    );
    expect(t.takeException(), isNull);
  });

  group('EventRow', () {
    testWidgets('the name stands out, a latency is a value, the time follows the clock', (t) async {
      final e = NetEvent(t: fixtureNow - 5 * 60000, kind: EventKind.spike, id: 'a', name: 'bob-pc', detail: '180 ms');
      await host(
        t,
        SegmentedList(
          children: [EventRow(event: e, onPressed: () {})],
        ),
        width: 600,
      );
      expect(find.text('High latency on bob-pc', findRichText: true), findsOneWidget);
      expect(find.text('180 ms'), findsOneWidget);
      expect(t.getTopLeft(find.text('5 min ago')).dx, lessThan(t.getTopLeft(find.text('180 ms')).dx));
      await host(t, SegmentedList(children: [EventRow(event: e, inDevice: true)]), width: 600);
      expect(t.getTopLeft(find.text('5 min ago')).dx, greaterThan(t.getTopLeft(find.text('180 ms')).dx));
    });

    testWidgets('every event of the fixture fits a phone with large text', (t) async {
      await host(
        t,
        SegmentedList(children: [for (final e in fixtureSnapshot.events) EventRow(event: e)]),
        size: const Size(360, 700),
        width: 328,
        textScale: 2,
      );
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('NumberHero: the number is read with what it counts', (t) async {
    final sem = t.ensureSemantics();
    for (final (size, scale) in [(const Size(1280, 800), 1.0), (const Size(820, 900), 1.0), (const Size(360, 700), 2.0)]) {
      await host(
        t,
        const NumberHero(value: 7, outOf: 12, label: 'Online now', note: '+3 inactive'),
        size: size,
        width: size.width - 48,
        textScale: scale,
      );
      expect(find.bySemanticsLabel('Online now: 7/12'), findsOneWidget);
      await host(
        t,
        const NumberHero(
          value: 2,
          label: 'Waiting',
          rows: [Segment(child: Text('guest-laptop'))],
        ),
        size: size,
        width: size.width - 48,
        textScale: scale,
      );
      expect(find.bySemanticsLabel('Waiting: 2'), findsOneWidget);
      expect(t.takeException(), isNull, reason: '$size x$scale');
    }
    sem.dispose();
  });

  group('charts', () {
    testWidgets('each says in words what it draws', (t) async {
      final sem = t.ensureSemantics();
      await host(
        t,
        const Column(
          children: [
            AvailabilityStrip(beats: [null, 0, .2, .5, .7, .95, 1], semanticLabel: 'strip'),
            LatencyLine(samples: [10, null, 12, 30, 11], median: 11, previous: 20, semanticLabel: 'line'),
            DailyBars(values: [1, 5, 3], split: [0, 1, 0], semanticLabel: 'bars'),
          ],
        ),
      );
      for (final label in ['strip', 'line', 'bars']) {
        expect(find.bySemanticsLabel(label), findsOneWidget);
      }
      expect(find.text('11 median'), findsOneWidget);
      expect(find.text('20 week before'), findsOneWidget);
      sem.dispose();
    });

    testWidgets('a slot without data is a low tick, not a zero', (t) async {
      final c = netmapScheme(Brightness.light);
      await host(t, const AvailabilityStrip(beats: [null, 0, 1], semanticLabel: 'strip', ends: false));
      const w = (400 - 59) / 60;
      expect(
        t.renderObject<RenderBox>(find.descendant(of: find.byType(AvailabilityStrip), matching: find.byType(CustomPaint))),
        paints
          ..rrect(
            rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(0, 36, w, 4), const Radius.circular(2)),
            color: c.surfaceContainerHighest,
          )
          ..rrect(
            rrect: RRect.fromRectAndRadius(const Rect.fromLTWH(w + 1, 0, w, 40), const Radius.circular(2)),
            color: LinkColors.light.offline.mark,
          )
          ..rrect(color: c.primary),
      );
    });

    testWidgets('no data: nothing is drawn, nothing fails', (t) async {
      await host(
        t,
        const Column(
          children: [
            AvailabilityStrip(beats: [], semanticLabel: 'a'),
            LatencyLine(samples: [], semanticLabel: 'b'),
            LatencyLine(samples: [null, null], median: 3, semanticLabel: 'c'),
            DailyBars(values: [], semanticLabel: 'd'),
            DailyBars(values: [0, 0], semanticLabel: 'e'),
          ],
        ),
      );
      expect(t.takeException(), isNull);
    });
  });

  group('ProblemBanner', () {
    testWidgets('nothing when all is well', (t) async {
      await host(t, const ProblemBanner());
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('the server does not answer: how old the data is, and it goes on', (t) async {
      await host(
        t,
        const ProblemBanner(),
        live: LiveState(snap: fixtureSnapshot, me: fixtureMe, offline: true, receivedAt: fixtureNow - 4 * 60000),
      );
      expect(find.text("Netmap isn't answering"), findsOneWidget);
      expect(find.text('data from 4 min ago'), findsOneWidget);
      (containerOf(t).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 60000);
      await t.pump();
      expect(find.text('data from 5 min ago'), findsOneWidget);
    });

    testWidgets('data that stops arriving becomes a problem by itself', (t) async {
      await host(t, const ProblemBanner());
      (containerOf(t).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 10 * 60000);
      await t.pump();
      expect(find.text("Netmap isn't answering"), findsOneWidget);
    });
  });

  testWidgets('loading moves, and stands still with reduced motion', (t) async {
    await host(t, const LoadingBlock());
    await t.pump(const Duration(seconds: 2));
    expect(t.binding.hasScheduledFrame, isTrue);
    await host(t, const LoadingBlock(), reduced: true);
    await t.pump();
    expect(t.binding.hasScheduledFrame, isFalse);
    expect(find.text('Loading…'), findsOneWidget);
  });

  group('motion', () {
    Widget page(int i) => Arrive(key: ValueKey(i), child: Text('$i'));
    testWidgets('a new pane comes up; the first one is simply there', (t) async {
      await host(t, page(1));
      expect(t.binding.hasScheduledFrame, isFalse);
      final at = t.getTopLeft(find.text('1')).dy;
      await host(t, page(2));
      expect(t.getTopLeft(find.text('2')).dy, greaterThan(at));
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(t.getTopLeft(find.text('2')).dy, at);
      expect(t.binding.hasScheduledFrame, isFalse);
      await host(t, page(3), reduced: true);
      expect(t.getTopLeft(find.text('3')).dy, at);
    });

    testWidgets('the shape travels from where the device was pressed to its header', (t) async {
      Widget scene({required bool open}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 300,
            child: Align(
              alignment: Alignment.topLeft,
              child: open
                  ? const ArrivingShape(
                      deviceId: 'a',
                      child: LinkShape(status: DeviceStatus.direct, size: 88),
                    )
                  : const LinkShape(status: DeviceStatus.direct, size: 44),
            ),
          ),
        ],
      );
      await host(t, scene(open: false));
      departShape(t.element(find.byType(LinkShape)), 'a');
      await host(t, scene(open: true));
      // one that travels, one that keeps its place
      expect(find.byType(LinkShape), findsNWidgets(2));
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(find.byType(LinkShape), findsOneWidget);
      expect(t.getSize(find.byType(LinkShape)), const Size(88, 88));
      expect(t.binding.hasScheduledFrame, isFalse);
    });
  });
}

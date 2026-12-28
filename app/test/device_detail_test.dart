// The detail of a device, alone: every state it can be in, at the widths of
// the places that show it.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/pages/device_detail.dart';
import 'package:netmap/theme/theme.dart';
import 'package:netmap/widgets/charts.dart';
import 'package:netmap/widgets/event_row.dart';
import 'package:netmap/widgets/tone_block.dart';

import 'harness.dart';
import 'widgets/host.dart';

const _day = 86400000;

LiveState withNode(NetNode n) => LiveState(
  snap: Snapshot(networkId: 'n', networkName: 'n', updatedAt: fixtureNow - 5000, pollSeconds: 20, nodes: [n]),
  receivedAt: fixtureNow - 3000,
);

Color headerColor(WidgetTester t) =>
    t.widget<ToneBlock>(find.descendant(of: find.byType(DeviceDetail), matching: find.byType(ToneBlock)).first).color!;

void main() {
  const states = {
    // id: name, what the header says to a screen reader, the state's container
    '0000000005': 'bob-phone, Bob, Direct, Phone',
    '0000000003': 'alice-phone, You, Alice, Through a relay, Phone',
    '0000000007': 'carol-pc, Carol, No reply, Computer',
    '0000000004': 'alice-laptop, Alice, Offline, Laptop',
    '000000000d': 'lab-pi, Lab, Offline, Inactive, Server',
    '0000000001': 'nas, Hub, Online, Server',
  };
  final colors = {
    '0000000005': LinkColors.light.direct,
    '0000000003': LinkColors.light.relay,
    '0000000007': LinkColors.light.oneWay,
    '0000000004': LinkColors.light.offline,
    '000000000d': LinkColors.light.inactive,
    '0000000001': LinkColors.light.online,
  };

  for (final MapEntry(key: id, value: label) in states.entries) {
    testWidgets('$label: colour, one description in words, at every width and text size', (t) async {
      final sem = t.ensureSemantics();
      for (final width in [320.0, 360.0, 400.0, 648.0, 720.0, 1104.0]) {
        for (final scale in [1.0, 2.0]) {
          await host(
            t,
            DeviceDetail(id: id),
            size: Size(width + 48, 1000),
            width: width,
            textScale: scale,
          );
          expect(t.takeException(), isNull, reason: '$width $scale');
          expect(find.bySemanticsLabel(label), findsOneWidget);
          expect(headerColor(t), colors[id]!.container);
          expect(t.binding.hasScheduledFrame, isFalse);
        }
      }
      sem.dispose();
    });
  }

  testWidgets('one column in a pane, two from 700', (t) async {
    double x(String text) => t.getTopLeft(find.text(text)).dx;
    double y(String text) => t.getTopLeft(find.text(text)).dy;
    await host(t, const DeviceDetail(id: '0000000002'));
    expect(x('Technical details'), x('Latency over time'));
    expect(y('Technical details'), greaterThan(y('Packets, 30 days')));
    await host(t, const DeviceDetail(id: '0000000002'), width: 699);
    expect(x('Technical details'), x('Latency over time'));
    await host(t, const DeviceDetail(id: '0000000002'), width: 700);
    expect(x('Technical details'), greaterThan(x('Latency over time')));
    expect(y('Technical details'), closeTo(y('Latency over time'), 1));
  });

  testWidgets('figures: side by side, one above the other where words would be cut', (t) async {
    await host(t, const DeviceDetail(id: '0000000002'), width: 360);
    double y(String text) => t.getTopLeft(find.text(text)).dy;
    expect(y('Speed'), y('Last seen'));
    expect(find.text('47 ms'), findsOneWidget);
    expect(find.text('typical'), findsOneWidget);
    expect(find.text('96.4%'), findsOneWidget);
    await host(t, const DeviceDetail(id: '0000000002'), width: 360, textScale: 2);
    expect(y('Last seen'), greaterThan(y('47 ms')));
  });

  testWidgets('no history and no metrics: only what is known, and no hole beside it', (t) async {
    final node = NetNode(id: 'aaaaaaaaaa', name: 'zoe-pc', online: false, lastSeen: fixtureNow - 2 * _day);
    await host(t, const DeviceDetail(id: 'aaaaaaaaaa'), width: 900, live: withNode(node));
    expect(find.text('2 days ago'), findsOneWidget);
    expect(find.text('Node ID'), findsOneWidget);
    for (final gone in ['Speed', 'Availability, 24 hours', 'Latency over time', 'Packets, 30 days', 'Recent events', 'ZeroTier address']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.byType(AvailabilityStrip), findsNothing);
    expect(t.getTopLeft(find.text('Technical details')).dx, t.getTopLeft(find.byType(DeviceDetail)).dx);

    await t.pumpWidget(const SizedBox());
    await host(
      t,
      const DeviceDetail(id: 'b'),
      live: withNode(const NetNode(id: 'b', name: 'zoe-pc')),
    );
    expect(find.text('never seen'), findsOneWidget);
    // online, but the hub cannot say how
    await t.pumpWidget(const SizedBox());
    await host(
      t,
      const DeviceDetail(id: 'c'),
      live: withNode(const NetNode(id: 'c', name: 'zoe-pc', online: true)),
    );
    expect(find.text('Online'), findsOneWidget);
    expect(find.text('Goes through'), findsNothing);
  });

  testWidgets('the hub: its word instead of an owner, no speed from itself', (t) async {
    await host(t, const DeviceDetail(id: '0000000001'));
    expect(find.text('Hub'), findsOneWidget);
    expect(find.textContaining("'s server"), findsNothing);
    expect(find.text('Speed'), findsNothing);
    expect(find.text('Latency over time'), findsNothing);
    expect(find.text('Packets, 30 days'), findsOneWidget);
  });

  testWidgets('its last events, without a link to itself', (t) async {
    await host(t, const DeviceDetail(id: '0000000009'));
    expect(find.byType(EventRow), findsNWidgets(2));
    expect(t.widgetList<EventRow>(find.byType(EventRow)).every((e) => e.onPressed == null), isTrue);
  });

  testWidgets('addresses and the id can be copied', (t) async {
    final copied = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await host(t, const DeviceDetail(id: '0000000009'));
    for (final text in ['10.147.17.10', '0000000009']) {
      await t.ensureVisible(find.bySemanticsLabel('Copy $text'));
      await t.tap(find.bySemanticsLabel('Copy $text'));
      await t.pump();
    }
    expect(copied, ['10.147.17.10', '0000000009']);
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('beside the map: a button gives the place back, also when the device is gone', (t) async {
    for (final id in ['0000000002', 'gone']) {
      for (final width in [360.0, 900.0]) {
        var closed = 0;
        await host(
          t,
          DeviceDetail(id: id, onClose: () => closed++),
          width: width,
        );
        final button = find.bySemanticsLabel('Close');
        expect(t.getSize(button), const Size(48, 48));
        await t.tap(button);
        expect(closed, 1);
      }
    }
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('its link changes: the header takes the new colours on a spring, at once with reduced motion', (t) async {
    NetNode node({required bool relayed}) =>
        NetNode(id: 'a', name: 'zoe-pc', online: true, relayed: relayed, link: relayed ? Link.relay : Link.wan);
    for (final reduced in [false, true]) {
      await t.pumpWidget(const SizedBox());
      await host(
        t,
        const DeviceDetail(id: 'a'),
        live: withNode(node(relayed: false)),
        reduced: reduced,
      );
      containerOf(t).read(liveProvider.notifier).accept(withNode(node(relayed: true)).snap!);
      await t.pump();
      expect(headerColor(t), reduced ? LinkColors.light.relay.container : LinkColors.light.direct.container);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(headerColor(t), LinkColors.light.relay.container);
      expect(find.text('Through a relay'), findsOneWidget);
      expect(t.binding.hasScheduledFrame, isFalse);
    }
  });
}

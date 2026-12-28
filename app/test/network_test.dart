import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart' hide Route;
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/pages/network/chain.dart';
import 'package:netmap/pages/network/figures.dart';
import 'package:netmap/theme/theme.dart';
import 'package:netmap/widgets/banner.dart';
import 'package:netmap/widgets/device_row.dart';

import 'harness.dart';
import 'page_checks.dart';

const en = Locale('en');
const tall = Size(1440, 3200);

LiveState live({Health? health, List<NetNode>? nodes, bool? metrics = true, String? error, NetConfig? net}) {
  final s = fixtureSnapshot;
  return LiveState(
    snap: Snapshot(
      updatedAt: s.updatedAt,
      networkId: s.networkId,
      networkName: s.networkName,
      net: net ?? s.net,
      nodes: nodes ?? s.nodes,
      metrics: metrics,
      health: health ?? s.health,
      error: error,
    ),
    me: fixtureMe,
    receivedAt: fixtureNow - 3000,
  );
}

Finder chain(IconData icon) => find.descendant(of: find.byType(ChainRow), matching: find.byIcon(icon));

void main() {
  testWidgets('network: the address of the hub is not a fault when it differs from the pool', (t) async {
    await pumpApp(t, size: const Size(1440, 2300), location: '/network');
    final received = find.textContaining('ricevuto: 10.');
    expect(received, findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(of: received, matching: find.byType(ChainRow)),
        matching: find.byIcon(Symbols.cancel_rounded),
      ),
      findsNothing,
    );
    expect(t.widget<Text>(received).style?.color, Theme.of(t.element(received)).colorScheme.onSurfaceVariant);
  });

  group('the chain', () {
    const cfg = NetConfig(
      dns: Dns(domain: 'home.zt', servers: ['10.0.0.1']),
      routes: [
        Route(target: '10.0.0.0/24'),
        Route(target: '10.1.0.0/24', via: '10.0.0.1'),
      ],
      pools: [Pool(start: '10.0.0.1', end: '10.0.0.9')],
    );
    List<(ChainStatus?, bool, bool)> of(ZtLocalNetwork? local) => [
      for (final i in chainOf(cfg, local)) (i.status, i.receivedFault, i.fault),
    ];

    test('all received and allowed: no fault, the address differs', () {
      final items = chainOf(cfg, ZtLocalNetwork(dns: cfg.dns, routes: cfg.routes, addresses: const ['10.0.0.5/24'], allowDNS: true));
      expect(items.map((i) => i.status), everyElement(ChainStatus.applied));
      expect(items.map((i) => i.fault), everyElement(isFalse));
      expect(items.map((i) => i.differs), [false, false, false, true]);
    });

    test('no DNS configured and none received: nothing to apply, no fault', () {
      const noDns = NetConfig(
        pools: [Pool(start: '10.0.0.1', end: '10.0.0.9')],
      );
      final dns = chainOf(noDns, const ZtLocalNetwork(addresses: ['10.0.0.5/24'])).first;
      expect((dns.unused, dns.fault, dns.differs, dns.known), (true, false, false, true));
      // a DNS that ZTNET no longer has is still a fault
      final old = chainOf(
        noDns,
        const ZtLocalNetwork(
          dns: Dns(domain: 'old.zt'),
          addresses: ['10.0.0.5/24'],
        ),
      ).first;
      expect((old.unused, old.fault), (false, true));
    });

    test('nothing received: a fault everywhere, the address too', () {
      expect(of(const ZtLocalNetwork()), List.filled(4, (ChainStatus.notApplied, true, true)));
    });

    test('received and not allowed', () {
      final local = ZtLocalNetwork(dns: cfg.dns, routes: cfg.routes, addresses: const ['10.0.0.5/24'], allowManaged: false);
      expect(of(local), List.filled(4, (ChainStatus.notAllowed, false, true)));
    });

    test('another DNS than the configured one is a fault, a route by another way is not received', () {
      final items = chainOf(
        cfg,
        const ZtLocalNetwork(
          dns: Dns(domain: 'old.zt'),
          routes: [
            Route(target: '10.0.0.0/24'),
            Route(target: '10.1.0.0/24'),
          ],
          addresses: ['10.0.0.5/24'],
          allowDNS: true,
        ),
      );
      expect(items.map((i) => i.receivedFault), [true, false, true, false]);
      expect(items[0].status, ChainStatus.applied);
      expect(items[2].status, ChainStatus.notApplied);
    });

    test('the hub cannot be asked: unknown, never a fault', () {
      expect(of(null), List.filled(4, (null, false, false)));
    });
  });

  testWidgets('network: without a DNS its row says none, with no status', (t) async {
    final s = fixtureSnapshot;
    await pumpApp(
      t,
      size: tall,
      location: '/network',
      locale: en,
      live: live(
        net: NetConfig(routes: s.net!.routes, pools: s.net!.pools),
        health: Health(
          local: ZtLocalNetwork(addresses: const ['10.147.17.176/24'], routes: s.net!.routes, allowManaged: true),
        ),
      ),
    );
    final row = find.byType(ChainRow).first;
    expect(find.descendant(of: row, matching: find.text('none')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.byType(Icon)), findsNothing);
  });

  test('the axis: few marks, at round values', () {
    expect(axisTicks(87), [0, 25, 50, 75]);
    expect(axisTicks(110), [0, 50, 100]);
    expect(axisTicks(2.2), [0, 1, 2]);
    expect(axisTicks(0), [0]);
    for (final top in [.4, 7.0, 333.0, 4800.0, 99999.0]) {
      expect(axisTicks(top).length, lessThanOrEqualTo(5));
    }
  });

  testWidgets('network: nothing received', (t) async {
    final h = fixtureSnapshot.health!;
    await openApp(
      t,
      '/network',
      size: tall,

      live: live(
        health: Health(zt: h.zt, local: const ZtLocalNetwork()),
      ),
    );
    expect(find.text('not received'), findsNWidgets(4));
    expect(find.text('not applied'), findsNWidgets(4));
    expect(chain(Symbols.check_circle_rounded), findsNothing);
  });

  testWidgets('network: the service answers, but not about this network', (t) async {
    await openApp(
      t,
      '/network',
      size: tall,

      live: live(health: Health(zt: fixtureSnapshot.health!.zt)),
    );
    expect(find.byType(ChainRow), findsNWidgets(4));
    expect(chain(Symbols.cancel_rounded), findsNothing);
    expect(chain(Symbols.check_circle_rounded), findsNothing);
    expect(find.text("The local ZeroTier service can't be queried"), findsOneWidget);
  });

  testWidgets('network: no local service, no metrics', (t) async {
    await openApp(
      t,
      '/network',
      size: tall,

      live: live(health: const Health(localReason: 'refused'), metrics: false),
    );
    expect(find.descendant(of: find.byType(Notice), matching: find.textContaining('network_mode')), findsOneWidget);
    expect(find.byType(ChainRow), findsNothing);
    expect(find.text('Service'), findsNothing);
    expect(find.text('ZeroTier metrics are off'), findsOneWidget);
    // said as it is, not as a fault: the banner is for those
    expect(find.descendant(of: find.byType(ProblemBanner), matching: find.byType(Text)), findsNothing);
  });

  testWidgets('network: the service of the hub is down', (t) async {
    final h = Health(zt: const ZtStatus(tcpFallback: true), local: fixtureSnapshot.health!.local);
    await openApp(
      t,
      '/network',
      size: tall,

      live: live(health: h),
    );
    final links = t.element(find.text('Service')).links;
    expect(t.widget<Text>(find.text('Not answering')).style!.color, links.oneWay.mark);
    expect(t.widget<Text>(find.text('active')).style!.color, links.relay.mark);
    // version, port mapping: not known, and said so
    expect(find.text('unknown'), findsNWidgets(2));
  });

  testWidgets('network: ZTNET does not answer, how old the data is', (t) async {
    await openApp(
      t,
      '/network',
      size: tall,

      live: live(error: 'timeout'),
    );
    expect(find.descendant(of: find.byType(ProblemBanner), matching: find.textContaining('just now')), findsOneWidget);
    expect(find.text('Online now'), findsOneWidget);
  });

  testWidgets('network: just created, no device and no history', (t) async {
    final h = fixtureSnapshot.health!;
    final empty = Health(
      zt: h.zt,
      local: h.local,
      bytes: const NodeBytes(total: UdpTcp(0, 0), days: []),
    );
    for (final width in [390.0, 768.0, 1440.0]) {
      await openApp(
        t,
        '/network',
        size: Size(width, 3000),

        live: live(health: empty, nodes: const [], net: const NetConfig()),
      );
      expect(t.takeException(), isNull);
      expect(find.bySemanticsLabel('Online now: 0/0'), findsOneWidget);
      // metrics are on: nothing went through yet
      expect(find.text('0 B'), findsOneWidget);
      for (final gone in ['ZeroTier metrics are off', 'Performance over time', 'Devices by type', 'ZeroTier versions', 'Typical latency']) {
        expect(find.text(gone), findsNothing);
      }
    }
  });

  testWidgets('network: blocks in pairs from 600 to 1079', (t) async {
    for (final (width, pairs) in [(1440.0, false), (768.0, true), (390.0, false)]) {
      await openApp(t, '/network', size: Size(width, 3200));
      final number = t.getRect(find.text('Online now')), figure = t.getRect(find.text('Typical latency'));
      expect(figure.left > number.right, pairs);
      final id = t.getRect(find.text('Network ID')), kind = t.getRect(find.text('Private'));
      expect(kind.left > id.right, pairs);
      final types = t.getRect(find.text('Devices by type')), hub = t.getRect(find.text('ZeroTier on nas'));
      expect(types.left > hub.right, width >= 600);
    }
  });

  testWidgets('network: still at rest, and nothing is worked out again', (t) async {
    await pumpApp(t, size: tall, location: '/network');
    final figures = containerOf(t).read(networkFiguresProvider);
    await expectStill(t);
    expect(containerOf(t).read(networkFiguresProvider), same(figures));
  });

  testWidgets('network: what is not in view is not built', (t) async {
    await pumpApp(t, size: const Size(1440, 700), location: '/network');
    expect(find.byType(DeviceRow, skipOffstage: false), findsNothing);
  });

  testWidgets('network: at twice the text size every width holds, in both languages', (t) async {
    textScale(t, 2);
    for (final width in [390.0, 600.0, 768.0, 1080.0, 1440.0]) {
      for (final locale in [en, const Locale('it')]) {
        await openApp(t, '/network', size: Size(width, 9000), locale: locale);
        expect(t.takeException(), isNull, reason: '$width $locale');
        expect(find.byType(DeviceRow), findsNWidgets(2));
      }
    }
  });

  testWidgets('network: by keyboard, copy the id and open a device', (t) async {
    final copied = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text']);
      return null;
    });
    await openApp(t, '/network', size: tall);
    for (var i = 0; i < 20 && copied.isEmpty; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      if (focused()?.startsWith('Copy') ?? false) await t.sendKeyEvent(LogicalKeyboardKey.enter);
    }
    expect(copied, [fixtureSnapshot.networkId]);
    await t.pump(const Duration(seconds: 3));
    await tabTo(t, 'alice-pc, 47 ms');
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Node ID'), findsOneWidget);
  });

  testWidgets('network: read out in whole sentences', (t) async {
    final sem = t.ensureSemantics();
    await openApp(t, '/network', size: tall);
    for (final label in ['4 computers', 'PC-Dave: online 94.8% of the last 24 hours', 'PC-Dave, 36 ms']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    // a route without its own heading still says what it is
    expect(find.bySemanticsLabel(RegExp(r'^Routes\n192\.168\.1\.0/24')), findsOneWidget);
    for (final title in ['Performance over time', 'Configured, received, applied', 'Through a relay']) {
      expect(t.getSemantics(find.text(title).first).flagsCollection.isHeader, isTrue);
    }
    sem.dispose();
  });
}

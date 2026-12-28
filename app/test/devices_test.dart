import 'dart:async';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/pages/device_detail.dart';
import 'package:netmap/widgets/clock_text.dart';
import 'package:netmap/widgets/device_row.dart';
import 'package:netmap/widgets/filter_tiles.dart';
import 'package:netmap/widgets/icon_action.dart';
import 'package:netmap/widgets/link_shape.dart';

import 'harness.dart';

const phone = Size(390, 844);
const tablet = Size(768, 1024);

void main() {
  search();
  layout();
  routes();
  motion();
  testWidgets('devices: search by person, filter by link', (t) async {
    await pumpApp(t, location: '/devices');
    await t.enterText(find.byType(TextField).first, 'carol');
    await t.pump();
    expect(find.text('carol-pc'), findsOneWidget);
    expect(find.text('carol2-pc'), findsOneWidget);
    expect(find.text('bob-phone'), findsNothing);

    await t.enterText(find.byType(TextField).first, '');
    await t.tap(find.descendant(of: find.byType(FilterTiles<DeviceStatus?>), matching: find.text('Tramite relay')));
    await t.pump();
    expect(find.text('frank-console'), findsOneWidget);
    expect(find.text('alice-pc'), findsNothing);
  });

  testWidgets('devices: inactive devices are always listed, with the word', (t) async {
    await pumpApp(t, location: '/devices');
    await t.scrollUntilVisible(find.text('lab-pi'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Inattivo'), findsWidgets);
  });

  testWidgets('a device: link in the header, numbers, then its technical details, all shown', (t) async {
    await pumpApp(t, location: '/devices/0000000003');
    expect(find.text('alice-phone'), findsWidgets);
    final detail = find.byType(DeviceDetail);
    for (final text in ['Tramite relay', 'telefono di Alice', 'Tu']) {
      expect(find.descendant(of: detail, matching: find.text(text)), findsOneWidget);
    }
    // no explanatory sentence, no "—" for unknown numbers
    expect(find.textContaining('strada diretta'), findsNothing);
    expect(find.text('—'), findsNothing);
    expect(find.text('Ultimo contatto'), findsOneWidget);
    // technical details shown at once: nothing to expand
    expect(find.byType(ExpansionTile), findsNothing);
    expect(find.byType(TextButton), findsNothing);
    expect(find.text('Dettagli tecnici'), findsOneWidget);
    expect(find.text('ID nodo'), findsOneWidget);
    expect(find.text('Indirizzo ZeroTier'), findsWidgets);
  });

  testWidgets('wide devices page: never an empty pane', (t) async {
    await pumpApp(t, location: '/devices');
    await t.pump();
    // you (alice-phone) are shown on the right
    expect(find.text('ID nodo'), findsOneWidget);
    expect(find.textContaining('telefono di Alice'), findsOneWidget);
  });

  testWidgets('search lives only in Devices: no global search', (t) async {
    await pumpApp(t);
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyK);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pump();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Cerca (Ctrl K)'), findsNothing);
  });
}

/// lets the springs end, and says whether anything still moves
Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(seconds: 1));
  await t.pump();
  expect(t.binding.hasScheduledFrame, isFalse);
}

Finder row(String name) => find.ancestor(of: find.text(name), matching: find.byType(DeviceRow));

void search() {
  testWidgets('search by address; nothing found says for what, and clearing it brings all back', (t) async {
    await pumpApp(t, location: '/devices', size: phone, locale: const Locale('en'));
    final field = find.byType(TextField);
    expect(find.bySemanticsLabel('Clear'), findsNothing);
    await t.enterText(field, '10.147.17.6');
    await t.pump();
    expect(find.byType(DeviceRow), findsOneWidget);
    expect(row('bob-phone'), findsOneWidget);

    await t.enterText(field, 'Printer');
    await t.pump();
    expect(find.byType(DeviceRow), findsNothing);
    expect(find.text('No device matches'), findsOneWidget);
    expect(find.text('Printer'), findsNWidgets(2));

    await t.tap(find.bySemanticsLabel('Clear'));
    await t.pump();
    expect(row('alice-pc'), findsOneWidget);
    expect(find.bySemanticsLabel('Clear'), findsNothing);
    // ready for other words
    expect(t.widget<TextField>(field).focusNode!.hasFocus, isTrue);
  });

  testWidgets('filters count the devices, people the ones online', (t) async {
    final sem = t.ensureSemantics();
    await pumpApp(t, location: '/devices', size: phone, locale: const Locale('en'));
    for (final label in ['All, 12', 'Direct, 4', 'Through a relay, 2', 'No reply, 1', 'Offline, 4', 'Inactive, 1']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    expect(find.text('2/3 online'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Offline, 4'));
    await t.pump();
    expect(find.byType(DeviceRow), findsNWidgets(4));
    sem.dispose();
  });

  testWidgets('the field keeps its name when it is filled', (t) async {
    final sem = t.ensureSemantics();
    await pumpApp(t, location: '/devices', size: phone, locale: const Locale('en'));
    const name = 'Search by name, person or address';
    expect(t.getSemantics(find.byType(EditableText)).label, name);
    await t.enterText(find.byType(TextField), 'carol');
    await t.pump();
    final node = t.getSemantics(find.byType(EditableText));
    expect(node.label, name);
    expect(node.value, 'carol');
    sem.dispose();
  });
}

void layout() {
  testWidgets('people stand in two columns on a tablet, in one on a phone or with large text', (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    Offset at(String name) => t.getTopLeft(row(name).first);
    await pumpApp(t, location: '/devices', size: tablet);
    expect(at('bob-phone').dy, at('alice-laptop').dy);
    expect(at('bob-phone').dx, greaterThan(at('alice-laptop').dx));
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, location: '/devices', size: phone);
    expect(at('bob-phone').dx, at('alice-laptop').dx);
    t.platformDispatcher.textScaleFactorTestValue = 2;
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, location: '/devices', size: tablet);
    expect(at('alice-laptop').dx, 24);
    expect(t.getSize(row('alice-laptop')).width, 720);
    // the title stays on one line
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, location: '/devices', size: phone);
    expect(t.getRect(find.text('Dispositivi').first).right, lessThanOrEqualTo(374.5));
    expect(t.getRect(find.text('Dispositivi').first).height, lessThan(80));
  });

  testWidgets('a long list is built as it comes into view', (t) async {
    final s = bigSnapshot(extra: 80);
    for (final size in [phone, tablet, const Size(1440, 900)]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(
        t,
        location: '/devices',
        size: size,
        live: LiveState(snap: s, me: fixtureMe, receivedAt: fixtureNow - 3000),
      );
      expect(find.byType(DeviceRow, skipOffstage: false).evaluate().length, lessThan(60));
    }
    expect(s.nodes.length, greaterThan(150));
  });

  testWidgets('a long address leaves the name its room', (t) async {
    const long = 'fd80:56c2:e21c:0:199:9300:abcd:ef12';
    LiveState with_(String ip) => LiveState(
      snap: Snapshot(
        networkId: 'n',
        networkName: 'n',
        updatedAt: fixtureNow - 5000,
        nodes: [
          NetNode(id: 'a', name: 'alice-workstation-studio', ips: [ip], online: true, link: Link.lan),
        ],
      ),
      receivedAt: fixtureNow - 3000,
    );
    for (final size in [const Size(360, 800), phone, const Size(1280, 800)]) {
      final names = <Rect>[];
      for (final ip in ['192.168.178.108', long]) {
        await t.pumpWidget(const SizedBox());
        await pumpApp(t, location: '/devices', size: size, live: with_(ip));
        expect(t.takeException(), isNull, reason: '$size $ip');
        final line = find.descendant(of: find.byType(DeviceRow), matching: find.text(ip));
        expect(t.getRect(line).right, lessThanOrEqualTo(t.getRect(find.byType(DeviceRow)).right - 16 + .1));
        final text = t.renderObject<RenderParagraph>(find.descendant(of: line, matching: find.byType(RichText)));
        // whole when it is short, never on two lines
        expect(text.didExceedMaxLines, ip == long);
        expect(text.size.height, 16);
        names.add(t.getRect(find.descendant(of: find.byType(DeviceRow), matching: find.text('alice-workstation-studio'))));
      }
      // as wide as beside the longest IPv4, within a few pixels
      expect(names.last.height, names.first.height);
      expect((names.last.width - names.first.width).abs(), lessThan(4), reason: '$size $names');
    }
  });

  testWidgets('long names and text at twice the size: nothing overflows, in both languages', (t) async {
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final nodes = [
      for (final n in fixtureSnapshot.nodes)
        n.id == '0000000002'
            ? NetNode(
                id: n.id,
                name: 'alice-workstation-rendering-studio-averylongwordwithoutanyhyphen',
                ips: const ['10.147.17.108', 'fd80:56c2:e21c:0:199:9300:0:2'],
                online: true,
                link: Link.lan,
                spark: n.spark,
                beats: n.beats,
                uptime: n.uptime,
                traffic: n.traffic,
                latency30: n.latency30,
              )
            : n,
    ];
    final live = LiveState(
      snap: Snapshot(
        networkId: 'n',
        networkName: 'n',
        updatedAt: fixtureSnapshot.updatedAt,
        pollSeconds: 20,
        nodes: nodes,
        events: fixtureSnapshot.events,
      ),
      me: fixtureMe,
      receivedAt: fixtureNow - 3000,
    );
    for (final scale in [1.0, 2.0]) {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      for (final lang in ['it', 'en']) {
        for (final width in [360.0, 390.0, 600.0, 768.0, 1080.0, 1440.0]) {
          for (final location in ['/devices', '/devices/0000000002']) {
            await t.pumpWidget(const SizedBox());
            await pumpApp(t, location: location, size: Size(width, 900), locale: Locale(lang), live: live);
            expect(t.takeException(), isNull, reason: '$location $width $lang $scale');
          }
        }
      }
    }
  });
}

void routes() {
  Finder inDetail(String text) => find.descendant(of: find.byType(DeviceDetail), matching: find.text(text));

  testWidgets('wide: the first choice takes the place of /devices, a tap is a step of its own', (t) async {
    final steps = addresses(t);
    await pumpApp(t, location: '/devices');
    await t.pump();
    expect(steps.last, ('/devices/0000000003', true));
    await t.tap(row('bob-phone'));
    await settle(t);
    expect(steps.last, ('/devices/0000000005', false));
    expect(inDetail('bob-phone'), findsOneWidget);
    await browserAt(t, '/devices/0000000003');
    expect(inDetail('alice-phone'), findsOneWidget);
  });

  testWidgets('phone: a device is a page of its own, from its start; back finds the list where it was', (t) async {
    await pumpApp(t, location: '/devices', size: phone, locale: const Locale('en'));
    ScrollPosition position() => t.state<ScrollableState>(find.byType(Scrollable).first).position;
    await t.drag(find.byType(ListView), const Offset(0, -300));
    await t.pump(const Duration(seconds: 1));
    final at = position().pixels;
    expect(at, greaterThan(0));
    await t.tap(row('carol-pc'));
    await settle(t);
    expect(find.byType(DeviceRow), findsNothing);
    expect(inDetail('carol-pc'), findsOneWidget);
    expect(position().pixels, 0);
    await t.tap(find.text('Back'));
    await settle(t);
    expect(find.byType(DeviceDetail), findsNothing);
    expect(position().pixels, at);
    // and with the browser's own button
    await t.tap(row('carol-pc'));
    await settle(t);
    await browserAt(t, '/devices');
    expect(position().pixels, at);
  });

  group('wide, nothing chosen: who is watching is not known yet', () {
    final data = File('test/fixtures/snapshot.json').readAsBytesSync();
    Api api(Future<http.Response> Function() whoami) => Api(
      base: Uri.parse('http://netmap.test/'),
      sse: (_, {required onSnapshot, required onError}) => null,
      client: MockClient((r) => r.url.path == '/api/whoami' ? whoami() : Future.value(http.Response.bytes(data, 200))),
    );
    final you = http.Response('{"ip":"10.147.17.4","name":"alice-phone","id":"0000000003"}', 200);

    testWidgets('it waits, then opens yours', (t) async {
      final steps = addresses(t);
      await pumpApp(t, location: '/devices', api: api(() => Future.delayed(const Duration(milliseconds: 1500), () => you)));
      expect(find.byType(DeviceRow), findsWidgets);
      expect(find.byType(DeviceDetail), findsNothing);
      await t.pump(const Duration(seconds: 1));
      await t.pump();
      expect(inDetail('alice-phone'), findsOneWidget);
      expect(steps.map((s) => s.$1), isNot(contains('/devices/0000000002')));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a failed answer is asked for again in the meantime', (t) async {
      var n = 0;
      await pumpApp(t, location: '/devices', api: api(() async => n++ == 0 ? http.Response('down', 502) : you));
      await t.pump();
      expect(inDetail('alice-phone'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('not for ever: then the first device', (t) async {
      await pumpApp(t, location: '/devices', api: api(() => Completer<http.Response>().future));
      expect(find.byType(DeviceDetail), findsNothing);
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(inDetail('alice-pc'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('a visitor who is not a member waits for nothing', (t) async {
      await pumpApp(t, location: '/devices', api: api(() async => http.Response('{"ip":"192.168.1.5"}', 200)));
      await t.pump();
      expect(find.byType(DeviceDetail), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });

  testWidgets('the filter goes with the address: it is there after another page, and back does not walk through filters', (t) async {
    Finder filter(String word) => find.descendant(of: find.byType(FilterTiles<DeviceStatus?>), matching: find.text(word));
    for (final (size, start) in [(phone, '/devices'), (const Size(1280, 800), '/devices/0000000003')]) {
      await t.pumpWidget(const SizedBox());
      final steps = addresses(t);
      await pumpApp(t, location: start, size: size, locale: const Locale('en'));
      steps.clear();
      await t.tap(filter('Offline'));
      await settle(t);
      await t.tap(filter('Direct'));
      await settle(t);
      expect(steps, [('$start?f=offline', true), ('$start?f=direct', true)]);
      expect(find.byType(DeviceRow), findsNWidgets(4));
      // a device keeps it, and so does the way back
      await t.tap(row('bob-phone'));
      await settle(t);
      expect(steps.last, ('/devices/0000000005?f=direct', false));
      if (size == phone) {
        await t.tap(find.text('Back'));
        await settle(t);
        expect(find.byType(DeviceRow), findsNWidgets(4));
        expect(steps.last.$1, '/devices?f=direct');
      }
      // from another page
      final left = steps.last.$1;
      await t.tap(find.bySemanticsLabel('Network').first);
      await settle(t);
      expect(find.byType(FilterTiles<DeviceStatus?>), findsNothing);
      await browserAt(t, left);
      expect(find.byType(DeviceRow), findsNWidgets(4));
    }
  });

  testWidgets('a shared link to nobody says so', (t) async {
    for (final size in [phone, const Size(1280, 800)]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, location: '/devices/ffffffffff', size: size, locale: const Locale('en'));
      expect(inDetail('No device matches'), findsOneWidget);
      expect(inDetail('ffffffffff'), findsOneWidget);
    }
  });

  testWidgets('the keyboard opens a device from the list', (t) async {
    await pumpApp(t, location: '/devices', size: phone, locale: const Locale('en'));
    bool onRow() => FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<DeviceRow>()?.device.name == 'alice-pc';
    for (var i = 0; i < 25 && !onRow(); i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
    }
    expect(onRow(), isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(t);
    expect(inDetail('alice-pc'), findsOneWidget);
  });
}

void motion() {
  double header(WidgetTester t) => t.getTopLeft(find.descendant(of: find.byType(DeviceDetail), matching: find.byType(LinkShape)).first).dy;

  testWidgets('nothing moves at the first draw', (t) async {
    for (final location in ['/devices', '/devices/0000000005']) {
      for (final size in [phone, tablet, const Size(1280, 800)]) {
        await t.pumpWidget(const SizedBox());
        await pumpApp(t, location: location, size: size);
        await t.pump();
        expect(t.binding.hasScheduledFrame, isFalse, reason: '$location $size');
      }
    }
  });

  testWidgets('a device opens: its shape travels to the header, the page comes up, then all is still', (t) async {
    for (final size in [phone, const Size(1280, 800)]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, location: '/devices', size: size);
      await t.pump();
      await t.tap(row('bob-phone'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      final before = header(t);
      // one travels above the page, one keeps its place
      final shapes = find.byWidgetPredicate((w) => w is LinkShape && w.size == 88);
      expect(shapes, findsNWidgets(2));
      await settle(t);
      expect(shapes, findsOneWidget);
      expect(header(t), lessThan(before));
    }
  });

  testWidgets('reduced motion: a device is there in the same frame', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    for (final size in [phone, const Size(1280, 800)]) {
      await t.pumpWidget(const SizedBox());
      await pumpApp(t, location: '/devices', size: size);
      await t.pump();
      await t.tap(row('bob-phone'));
      await t.pump();
      final at = header(t);
      expect(find.byWidgetPredicate((w) => w is LinkShape && w.size == 88), findsOneWidget);
      await t.pump(const Duration(milliseconds: 100));
      expect(header(t), at);
      expect(t.binding.hasScheduledFrame, isFalse);
    }
  });

  testWidgets('a second passes: only the texts of the clock are built again', (t) async {
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    // home-tv: seen 10 s ago
    await pumpApp(t, location: '/devices/000000000c', size: const Size(1280, 2000), locale: const Locale('en'));
    final built = <Element>[];
    debugOnRebuildDirtyWidget = (e, _) => built.add(e);
    (ProviderScope.containerOf(t.element(find.byType(DeviceDetail))).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 1000);
    await t.pump();
    debugOnRebuildDirtyWidget = null;
    expect(built, isNotEmpty);
    for (final e in built) {
      // the provider's own plumbing, with no widget of the app under it
      if (e.widget.runtimeType.toString().contains('ProviderScope')) continue;
      expect(e.widget is ClockText || e.findAncestorWidgetOfExactType<ClockText>() != null, isTrue, reason: '${e.widget}');
    }
  });

  testWidgets('the clear button is as large as the others', (t) async {
    await pumpApp(t, location: '/devices', size: phone);
    await t.enterText(find.byType(TextField), 'x');
    await t.pump();
    expect(t.getSize(find.byType(IconAction)), const Size(48, 48));
  });
}

// Pumps the whole app with fixed data and a fixed clock: no timers, no
// network, the same picture every time (widget and golden tests).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/app/settings.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/app/router.dart';
import 'package:netmap/main.dart';

final Snapshot fixtureSnapshot = Snapshot.fromJson(jsonDecode(File('test/fixtures/snapshot.json').readAsStringSync()) as Json);
final WhoAmI fixtureMe = WhoAmI.fromJson(jsonDecode(File('test/fixtures/whoami.json').readAsStringSync()) as Json);

/// "now" in tests: 5 seconds after the fixture was taken
final int fixtureNow = fixtureSnapshot.updatedAt! + 5000;

class FakeLive extends LiveController {
  FakeLive(this.initial);
  final LiveState initial;
  @override
  LiveState build() => initial;
}

class FixedClock extends Clock {
  @override
  int build() => fixtureNow;
  void at(int ms) => state = ms;
}

class FixedTheme extends ThemeModeNotifier {
  FixedTheme(this.mode);
  final ThemeMode mode;
  @override
  ThemeMode build() => mode;
}

class FixedLocale extends LocaleNotifier {
  FixedLocale(this.locale);
  final Locale locale;
  @override
  Locale? build() => locale;
}

/// The address bar: what the browser is told, and whether it takes the place of
/// the last one.
List<(String, bool)> addresses(WidgetTester t) {
  final out = <(String, bool)>[];
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
    if (call.method == 'routeInformationUpdated') {
      final a = call.arguments as Map;
      out.add((a['uri'] as String, a['replace'] as bool));
    }
    return null;
  });
  addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, null));
  return out;
}

/// The browser's back button, which leads to [address].
Future<void> browserAt(WidgetTester t, String address) async {
  await t.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.navigation.name,
    const JSONMethodCodec().encodeMethodCall(MethodCall('pushRouteInformation', {'location': address, 'state': null})),
    (_) {},
  );
  await t.pump();
  await t.pump(const Duration(seconds: 1));
}

/// Pumps the app on [live], or on what [api] answers. ([frame]: around it.)
Future<void> pumpApp(
  WidgetTester t, {
  Size size = const Size(1280, 800),
  Locale locale = const Locale('it'),
  ThemeMode theme = ThemeMode.light,
  LiveState? live,
  Api? api,
  String location = '/',
  Widget Function(Widget app)? frame,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final app = ProviderScope(
    overrides: [
      if (api == null)
        liveProvider.overrideWith(() => FakeLive(live ?? LiveState(snap: fixtureSnapshot, me: fixtureMe, receivedAt: fixtureNow - 3000)))
      else
        apiProvider.overrideWithValue(api),
      clockProvider.overrideWith(FixedClock.new),
      themeModeProvider.overrideWith(() => FixedTheme(theme)),
      localeProvider.overrideWith(() => FixedLocale(locale)),
    ],
    child: NetmapApp(router: buildRouter(initialLocation: location)),
  );
  await t.pumpWidget(frame == null ? app : frame(app));
  await t.pump(const Duration(milliseconds: 600));
}

/// Presses the device called [name] on the map, and waits until it is open.
Future<void> openOnMap(WidgetTester t, String name) async {
  final sem = t.ensureSemantics();
  t.semantics.tap(find.semantics.byLabel(RegExp('^$name,')));
  await t.pumpAndSettle();
  sem.dispose();
}

/// A big network: the mock's members plus [extra] generated people with 1–4
/// devices each, in every state (for the 200-device checks).
Snapshot bigSnapshot({int extra = 60}) {
  const types = ['pc', 'phone', 'laptop', 'tablet', 'tv'];
  String who(int p) => String.fromCharCodes([for (var x = p + 1; x > 0; x ~/= 26) 97 + x % 26]);
  final nodes = [...fixtureSnapshot.nodes];
  var ip = 20;
  for (var p = 0; p < extra; p++) {
    final n = 1 + (p * 7) % 4;
    for (var d = 0; d < n; d++) {
      final k = (p + d) % 9;
      nodes.add(
        NetNode(
          id: 'g${p}_$d',
          name: '${who(p)}x-${types[(p + d) % types.length]}',
          ips: ['10.147.${18 + ip ~/ 250}.${ip++ % 250 + 1}'],
          online: k != 0 && k != 5,
          relayed: k == 3,
          halfOpen: k == 7,
          link: k == 1 || k == 4 ? Link.lan : (k == 3 ? Link.relay : Link.wan),
          latencyMs: 20.0 + k * 9,
          spark: [for (var i = 0; i < 30; i++) 20.0 + k * 9 + (i % 5)],
          uptime: k == 0 ? .4 : .98,
          lastSeen: fixtureNow - (k == 5 ? 20 : 1) * 86400000 ~/ (k == 0 ? 10 : 1),
        ),
      );
    }
  }
  return Snapshot(
    updatedAt: fixtureSnapshot.updatedAt,
    networkId: fixtureSnapshot.networkId,
    networkName: fixtureSnapshot.networkName,
    pollSeconds: 20,
    nodes: nodes,
    events: fixtureSnapshot.events,
    links: fixtureSnapshot.links,
    pending: fixtureSnapshot.pending,
    health: fixtureSnapshot.health,
  );
}

/// A larger network without the local ZeroTier service, as when its token
/// cannot be read: 43 members, 18 online and 16 inactive, with no latency, no
/// link type and no versions.
Snapshot noServiceSnapshot() {
  final now = fixtureNow;
  const day = 86400000;
  const online = [
    'alice-laptop',
    'alice-pc-3',
    'wendy-pc',
    'ruth-pc',
    'martin-pc',
    'grace-pc',
    'heidi-laptop',
    'bob-pc',
    'ivy-pc',
    'oliver-pc',
    'peggy-pc',
    'valentine-pc',
    'judy-laptop',
    'carol-pc',
    'ed-pc',
    'frank-pc',
    'frank-pc-2',
    'victor-pc',
  ];
  const recent = ['alice-pc', 'trent-pc', 'dave-pc', 'carol-laptop', 'ed-console', 'victor-laptop', 'walter-pc', 'diana-pc', 'erin-laptop'];
  const inactive = [
    'alice-console',
    'alice-pc-2',
    'alice-phone',
    'alice-tablet',
    'chloe-laptop',
    'simon-pc',
    'gloria-pc',
    'marvin-console',
    'zoey-pc',
    'quinn-pc',
    'abigail-pc',
    'henry-pc',
    'laura-pc',
    'edward-pc',
    'dave-pc-2',
    'dave-phone',
  ];
  var ip = 10;
  NetNode member(String name, {required bool on, required int seen}) => NetNode(
    id: name.hashCode.toUnsigned(40).toRadixString(16).padLeft(10, '0'),
    name: name,
    ips: ['10.147.17.${ip++}'],
    online: on,
    lastSeen: seen,
    uptime: on ? .9 : null,
  );
  return Snapshot(
    updatedAt: now - 5000,
    networkId: 'abcdef1234567890',
    networkName: 'NAS-Alice',
    pollSeconds: 20,
    nodes: [
      NetNode(id: '0000000001', name: 'server', ips: const ['10.147.17.1'], online: true, hub: true, lastSeen: now),
      for (final n in online) member(n, on: true, seen: now),
      for (final (i, n) in recent.indexed) member(n, on: false, seen: now - (i + 1) * day ~/ 2),
      for (final (i, n) in inactive.indexed) member(n, on: false, seen: now - (10 + i * 5) * day),
    ],
    links: const [
      QuickLink(name: 'Jellyfin', url: 'http://10.147.17.1:8096', up: true),
      QuickLink(name: 'Nextcloud', url: 'http://10.147.17.1:8080', up: true),
    ],
  );
}

/// [noServiceSnapshot] as seen from alice-pc-3
LiveState noServiceLive() {
  final s = noServiceSnapshot();
  final me = s.nodes.firstWhere((n) => n.name == 'alice-pc-3');
  return LiveState(
    snap: s,
    me: WhoAmI(ip: me.ips.first, id: me.id),
    receivedAt: fixtureNow - 3000,
  );
}

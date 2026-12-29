// The screenshots of the README and the guide (imgs/*.png), drawn by the app
// itself with the mock's data, in English. They are goldens too: if the app
// changes, this test fails until `npm run readme:images` makes them again, with
// the .webp files the pages show, so the README never shows an old interface.
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/live.dart';

import '../harness.dart';

const desktop = Size(1440, 900);
const _picture = ValueKey('picture');

void main() {
  /// [name]: the file in imgs/, at the root of the repository. [corner]: its
  /// round corners, transparent outside.
  void picture(
    String name, {
    Size size = desktop,
    ThemeMode theme = ThemeMode.light,
    String location = '/',
    LiveState? live,
    String? open,
    double corner = 27,
  }) => testWidgets(name, (t) async {
    await pumpApp(
      t,
      size: size,
      locale: const Locale('en'),
      theme: theme,
      location: location,
      live: live,
      frame: (app) => RepaintBoundary(
        key: _picture,
        child: ClipRRect(borderRadius: BorderRadius.circular(corner), child: app),
      ),
    );
    if (open != null) await openOnMap(t, open);
    await expectLater(find.byKey(_picture), matchesGoldenFile('../../../imgs/$name.png'));
  });

  picture('overview');
  picture('dark', theme: ThemeMode.dark); // the overview again, and the README's own picture of the dark theme
  picture('map', open: 'carol-pc');
  picture('map_dark', open: 'carol-pc', theme: ThemeMode.dark);
  picture('devices', location: '/devices/0000000002');
  picture('devices_dark', location: '/devices/0000000002', theme: ThemeMode.dark);
  picture('network', location: '/network');
  picture('network_dark', location: '/network', theme: ThemeMode.dark);
  // the whole Network page
  picture('stats', size: const Size(1440, 2300), location: '/network');
  picture('stats_dark', size: const Size(1440, 2300), location: '/network', theme: ThemeMode.dark);
  picture('phone', size: const Size(390, 844), corner: 32);
  picture('phone_dark', size: const Size(390, 844), corner: 32, theme: ThemeMode.dark);
  final many = LiveState(snap: bigSnapshot(extra: 80), me: fixtureMe, receivedAt: fixtureNow - 3000);
  picture('big', live: many);
  picture('big_dark', live: many, theme: ThemeMode.dark);
}

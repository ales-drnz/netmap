// Golden images of the pages: each one adds a page, a size, a theme or a state
// that the others do not show. The pictures of the README (../readme) are
// goldens too. `flutter test --update-goldens test/goldens` rewrites them after
// a wanted change; otherwise any pixel difference fails the test.
@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/live.dart';

import '../harness.dart';

const desktop = Size(1280, 800);
const tablet = Size(820, 1180);
const phone = Size(390, 844);

LiveState live({bool big = false, bool old = false}) => LiveState(
  snap: big ? bigSnapshot(extra: 80) : fixtureSnapshot,
  me: fixtureMe,
  receivedAt: fixtureNow - (old ? 240000 : 3000),
  offline: old,
);

void main() {
  void golden(
    String name, {
    required Size size,
    ThemeMode theme = ThemeMode.light,
    String location = '/',
    LiveState? live,
    Locale locale = const Locale('it'),
    String? open,
  }) => testWidgets(name, (t) async {
    await pumpApp(t, size: size, theme: theme, location: location, live: live, locale: locale);
    if (open != null) await openOnMap(t, open);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('$name.png'));
  });

  golden('map_desktop_light', size: desktop);
  golden('map_device_desktop_dark', size: desktop, theme: ThemeMode.dark, open: 'carol-pc');
  golden('map_old_data_tablet_dark', size: tablet, theme: ThemeMode.dark, live: live(old: true));
  golden('map_phone_light', size: phone);
  golden('map_200_devices_desktop_light', size: desktop, live: live(big: true));
  // no local ZeroTier service: every device that answers is only Online
  golden('map_no_service_wide_dark', size: const Size(1920, 1080), theme: ThemeMode.dark, live: noServiceLive());
  golden('map_no_service_phone_dark', size: phone, theme: ThemeMode.dark, live: noServiceLive());

  golden('devices_desktop_light', size: desktop, location: '/devices/0000000003');
  golden('devices_tablet_light_en', size: tablet, location: '/devices', locale: const Locale('en'));
  golden('device_phone_dark', size: phone, theme: ThemeMode.dark, location: '/devices/0000000002');

  golden('activity_desktop_dark', size: desktop, theme: ThemeMode.dark, location: '/activity');
  golden('activity_phone_light', size: phone, location: '/activity');

  golden('network_desktop_light', size: desktop, location: '/network');
  golden('network_phone_dark', size: phone, theme: ThemeMode.dark, location: '/network');
}

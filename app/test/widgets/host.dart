// One widget on a plain page, in the app's theme and language, for the tests
// of the shared parts.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/l10n/app_localizations.dart';
import 'package:netmap/theme/theme.dart';

import '../harness.dart';

final LiveState fixtureLive = LiveState(snap: fixtureSnapshot, me: fixtureMe, receivedAt: fixtureNow - 3000);

Future<void> host(
  WidgetTester t,
  Widget child, {
  Size size = const Size(1280, 800),
  double? width = 400,
  double textScale = 1,
  bool reduced = false,
  Brightness brightness = Brightness.light,
  LiveState? live,
  Locale locale = const Locale('en'),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [liveProvider.overrideWith(() => FakeLive(live ?? fixtureLive)), clockProvider.overrideWith(FixedClock.new)],
      child: MaterialApp(
        theme: netmapTheme(brightness),
        locale: locale,
        supportedLocales: L.supportedLocales,
        localizationsDelegates: const [L.delegate, ...GlobalMaterialLocalizations.delegates],
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduced, textScaler: TextScaler.linear(textScale)),
          child: FirstDraw(child: app!),
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Align(
                alignment: Alignment.topLeft,
                child: width == null ? child : SizedBox(width: width, child: child),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await t.pump();
}

ProviderContainer containerOf(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Scaffold).first));

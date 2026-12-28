// Checks every page with data has to pass: still at rest, readable at twice
// the text size, usable by keyboard.
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/widgets/clock_text.dart';

import 'harness.dart';

ProviderContainer containerOf(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(Scaffold).first));

/// Nothing asks for a frame; half a minute later (the data is not old yet) only the "x ago" texts are built.
Future<void> expectStill(WidgetTester t) async {
  expect(t.binding.hasScheduledFrame, isFalse);
  final built = <Widget>[];
  // riverpod marks its scope dirty in debug, to check who changes a provider
  bool ours(Widget w) => !'${w.runtimeType}'.contains('UncontrolledProviderScope');
  debugOnRebuildDirtyWidget = (e, _) => built.add(e.widget);
  try {
    // most seconds change no word: nothing is built
    (containerOf(t).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 1);
    await t.pump();
    expect(built.where(ours), isEmpty);
    (containerOf(t).read(clockProvider.notifier) as FixedClock).at(fixtureNow + 30000);
    await t.pump();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  // the texts, and what is inside them
  final strangers = built.where(ours).where((w) => w is! ClockText && w is! Text && w is! RichText && w is! DefaultSelectionStyle);
  expect(strangers, isEmpty);
  expect(t.binding.hasScheduledFrame, isFalse);
}

void textScale(WidgetTester t, double scale) {
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void reducedMotion(WidgetTester t) {
  t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// [pumpApp] from nothing: one test can open the app more than once.
Future<void> openApp(
  WidgetTester t,
  String location, {
  Size size = const Size(1280, 800),
  Locale locale = const Locale('en'),
  LiveState? live,
}) async {
  await t.pumpWidget(const SizedBox());
  await pumpApp(t, size: size, locale: locale, location: location, live: live);
}

/// The label of the control with the keyboard's focus.
String? focused() {
  String? label;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
    if (e.widget case Semantics(:final properties) when properties.label != null) {
      label = properties.label;
      return false;
    }
    return true;
  });
  return label;
}

Future<void> tabUntil(WidgetTester t, bool Function() there) async {
  for (var i = 0; i < 40 && !there(); i++) {
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
  }
  expect(there(), isTrue);
}

Future<void> tabTo(WidgetTester t, String label) => tabUntil(t, () => focused() == label);

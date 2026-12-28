import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/pages/device_detail.dart';
import 'package:netmap/widgets/filter_tiles.dart';

import 'harness.dart';

void main() {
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

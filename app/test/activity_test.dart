import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/model.dart';
import 'package:netmap/widgets/filter_tiles.dart';

import 'harness.dart';

void main() {
  testWidgets('activity: requests waiting first, once, filter by kind', (t) async {
    final sem = t.ensureSemantics();
    await pumpApp(t, location: '/activity');
    expect(find.bySemanticsLabel('In attesa: 2'), findsOneWidget);
    expect(find.text('guest-laptop'), findsOneWidget);
    // the waiting requests are not repeated as events; the revoked one says so
    expect(find.textContaining('guest-laptop'), findsOneWidget);
    expect(find.textContaining('old-laptop'), findsOneWidget);
    expect(find.textContaining('revocato'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(FilterTiles<EventFilter?>), matching: find.text('Latenza alta')));
    await t.pump();
    expect(find.textContaining('Latenza alta su'), findsWidgets);
    expect(find.textContaining('è andato offline'), findsNothing);
    expect(find.bySemanticsLabel('In attesa: 2'), findsNothing);
    sem.dispose();
  });

  testWidgets('activity: who dropped together is said, not behind a button', (t) async {
    await pumpApp(t, location: '/activity');
    await t.scrollUntilVisible(find.text('bob-tablet, carol2-pc, lab-pi'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.byType(TextButton), findsNothing);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

void main() {
  testWidgets('network: the address of the hub is not a fault when it differs from the pool', (t) async {
    await pumpApp(t, size: const Size(1440, 2300), location: '/network');
    final received = find.textContaining('ricevuto: 10.');
    expect(received, findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(of: received, matching: find.byType(Row)).first,
        matching: find.byType(Icon),
      ),
      findsNothing,
    );
    expect(t.widget<Text>(received).style?.color, Theme.of(t.element(received)).colorScheme.onSurfaceVariant);
  });
}

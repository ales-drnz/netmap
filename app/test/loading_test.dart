// The moment after Netmap has started, when it has not read the network yet.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/widgets/page_loading.dart';

import 'harness.dart';

void main() {
  testWidgets('a first visit is loading on every page, not an empty network', (t) async {
    final data = File('test/fixtures/snapshot.json').readAsBytesSync();
    final empty = utf8.encode(
      '{"updatedAt":null,"networkId":"abcdef1234567890","networkName":"abcdef1234567890","net":null,'
      '"links":[],"nodes":[],"events":[],"error":null}',
    );
    for (final size in [const Size(1280, 800), const Size(390, 844)]) {
      for (final location in ['/', '/devices', '/devices/0000000005', '/activity', '/network']) {
        await t.pumpWidget(const SizedBox());
        var n = 0;
        await pumpApp(
          t,
          size: size,
          locale: const Locale('en'),
          location: location,
          api: Api(
            base: Uri.parse('http://netmap.test/'),
            sse: (_, {required onSnapshot, required onError}) => null,
            client: MockClient(
              (r) async => r.url.path == '/api/whoami'
                  ? http.Response('{"ip":"10.147.17.4"}', 200)
                  : http.Response.bytes(n++ == 0 ? empty : data, 200),
            ),
          ),
        );
        expect(find.byType(PageLoading), findsOneWidget, reason: location);
        await t.pump(const Duration(seconds: 3));
        await t.pump();
        expect(find.byType(PageLoading), findsNothing, reason: location);
      }
    }
    await t.pumpWidget(const SizedBox());
  });
}

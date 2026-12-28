import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:netmap/data/api.dart';
import 'package:netmap/data/live.dart';
import 'package:netmap/data/status.dart';
import 'package:netmap/platform/sse_types.dart';

final _snapshot = File('test/fixtures/snapshot.json').readAsStringSync();

/// what the server says between its start and the end of its first poll, or of
/// a first poll that failed
String _empty({String? error}) => jsonEncode({
  'updatedAt': null,
  'networkId': 'abcdef1234567890',
  'networkName': 'abcdef1234567890',
  'net': null,
  'links': [
    {'name': 'Jellyfin', 'url': 'http://10.147.17.1:8096'},
  ],
  'nodes': <Object>[],
  'events': <Object>[],
  'error': error,
});

class FakeSse implements SseConnection {
  SseListener? onSnapshot;
  SseErrorListener? onError;
  bool closed = false;
  @override
  void close() => closed = true;
}

ProviderContainer containerWith({required http.Client client, FakeSse? sse, FakeSse Function()? streams}) {
  final c = ProviderContainer(
    overrides: [
      apiProvider.overrideWithValue(
        Api(
          client: client,
          base: Uri.parse('http://netmap.test/'),
          sse: (url, {required onSnapshot, required onError}) {
            final stream = streams?.call() ?? sse;
            stream?.onSnapshot = onSnapshot;
            stream?.onError = onError;
            return stream;
          },
        ),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

MockClient server({bool fail = false, List<String>? calls}) => MockClient((r) async {
  calls?.add(r.url.path);
  if (fail) return http.Response('down', 502);
  return switch (r.url.path) {
    '/api/nodes' => http.Response.bytes(utf8.encode(_snapshot), 200),
    '/api/whoami' => http.Response('{"ip":"10.147.17.4","name":"alice-phone","id":"0000000003"}', 200),
    _ => http.Response('nope', 404),
  };
});

void main() {
  test('without a stream it polls /api/nodes, and learns who is watching', () async {
    final calls = <String>[];
    final c = containerWith(client: server(calls: calls));
    c.listen(liveProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final s = c.read(liveProvider);
    expect(s.snap?.nodes, hasLength(13));
    expect(s.me?.id, '0000000003');
    expect(s.offline, isFalse);
    expect(calls, containsAll(['/api/nodes', '/api/whoami']));

    final net = c.read(networkProvider)!;
    expect(net.me?.name, 'alice-phone');
    expect(net.people.first.key, 'alice');
    expect(net.hub?.name, 'nas');
    expect(net.devices, hasLength(12));
  });

  test('snapshots arrive on the stream; an error after it opened marks the data stale', () async {
    final sse = FakeSse();
    final calls = <String>[];
    final c = containerWith(
      client: server(calls: calls),
      sse: sse,
    );
    c.listen(liveProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    sse.onSnapshot!(_snapshot);
    expect(c.read(liveProvider).snap?.networkName, 'home-net');
    sse.onError!(true);
    expect(c.read(liveProvider).offline, isTrue);
    expect(calls, isNot(contains('/api/nodes')));
    sse.onSnapshot!(_snapshot);
    expect(c.read(liveProvider).offline, isFalse);
  });

  test('a stream that never opens falls back to polling', () async {
    final sse = FakeSse();
    final calls = <String>[];
    final c = containerWith(
      client: server(calls: calls),
      sse: sse,
    );
    c.listen(liveProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    sse.onError!(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sse.closed, isTrue);
    expect(calls, contains('/api/nodes'));
    expect(c.read(liveProvider).snap, isNotNull);
  });

  test('a server that does not answer marks the page offline, and the problem is old data', () async {
    final c = containerWith(client: server(fail: true));
    c.listen(liveProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(liveProvider).offline, isTrue);
    expect(c.read(problemProvider), isA<Stale>());
  });

  /// the streams the page opens, one after the other
  (ProviderContainer, List<FakeSse>) withStreams(http.Client client) {
    final streams = <FakeSse>[];
    final c = containerWith(
      client: client,
      streams: () {
        streams.add(FakeSse());
        return streams.last;
      },
    );
    c.listen(liveProvider, (_, _) {});
    return (c, streams);
  }

  group('a stream the server closed for good', () {
    testWidgets('is opened again, after longer and longer, until it answers', (t) async {
      final calls = <String>[];
      final (c, streams) = withStreams(server(calls: calls));
      await t.pump();
      streams.last.onSnapshot!(_snapshot);
      // the first times, then never more than 30 seconds apart
      for (final seconds in [1, 2, 4, 8, 16, 30, 30]) {
        final n = streams.length;
        streams.last.onError!(n == 1, closed: true);
        expect(streams.last.closed, isTrue);
        expect(c.read(liveProvider).offline, isTrue);
        expect(c.read(networkProvider)!.devices, hasLength(12));
        await t.pump(Duration(milliseconds: seconds * 1000 - 1));
        expect(streams, hasLength(n));
        await t.pump(const Duration(milliseconds: 1));
        expect(streams, hasLength(n + 1), reason: '$seconds');
      }
      // it answers: all is well, and the next time starts from 1 second again
      streams.last.onSnapshot!(_snapshot);
      expect(c.read(liveProvider).offline, isFalse);
      final n = streams.length;
      streams.last.onError!(true, closed: true);
      await t.pump(const Duration(seconds: 1));
      expect(streams, hasLength(n + 1));
      // never by polling: this server has a stream
      expect(calls, isNot(contains('/api/nodes')));
      c.dispose();
    });

    testWidgets('a lost connection is left to the browser', (t) async {
      final (c, streams) = withStreams(server());
      await t.pump();
      streams.last.onSnapshot!(_snapshot);
      streams.last.onError!(true);
      await t.pump(const Duration(minutes: 1));
      expect(streams, hasLength(1));
      expect(streams.single.closed, isFalse);
      c.dispose();
    });

    testWidgets('one that never opened is not tried again: the page polls', (t) async {
      final calls = <String>[];
      final (c, streams) = withStreams(server(calls: calls));
      await t.pump();
      streams.last.onError!(false, closed: true);
      await t.pump(const Duration(seconds: 90));
      expect(streams, hasLength(1));
      expect(calls.where((p) => p == '/api/nodes').length, greaterThan(3));
      c.dispose();
    });

    testWidgets('nothing is opened after the page is gone', (t) async {
      final (c, streams) = withStreams(server());
      await t.pump();
      streams.last.onSnapshot!(_snapshot);
      streams.last.onError!(true, closed: true);
      c.dispose();
      await t.pump(const Duration(minutes: 1));
      expect(streams, hasLength(1));
    });
  });

  group('the server has just started and knows nothing yet', () {
    testWidgets('the data on the page stays', (t) async {
      final (c, streams) = withStreams(server());
      await t.pump();
      streams.last.onSnapshot!(_snapshot);
      final before = c.read(liveProvider);
      streams.last.onSnapshot!(_empty());
      expect(c.read(networkProvider)!.devices, hasLength(12));
      expect(c.read(liveProvider).receivedAt, before.receivedAt);
      // its first poll failed: the same data, and why it is old
      streams.last.onSnapshot!(_empty(error: 'ZTNET -> HTTP 500'));
      expect(c.read(networkProvider)!.devices, hasLength(12));
      final problem = c.read(problemProvider)! as Stale;
      expect(problem.ztnet, isTrue);
      expect(problem.since, before.snap!.updatedAt);
      streams.last.onSnapshot!(_snapshot);
      expect(c.read(liveProvider).snap!.error, isNull);
      c.dispose();
    });

    testWidgets('on a first visit there is no network yet, and nothing is wrong', (t) async {
      final (c, streams) = withStreams(server());
      await t.pump();
      streams.last.onSnapshot!(_empty());
      expect(c.read(networkProvider), isNull);
      expect(c.read(problemProvider), isNull);
      // the stream works: a later error is not a reason to poll
      streams.last.onSnapshot!(_snapshot);
      expect(c.read(networkProvider)!.devices, hasLength(12));
      c.dispose();
    });

    testWidgets('without a stream it asks again soon', (t) async {
      var n = 0;
      final c = containerWith(
        client: MockClient(
          (r) async => switch (r.url.path) {
            '/api/nodes' => http.Response.bytes(utf8.encode(n++ == 0 ? _empty() : _snapshot), 200),
            _ => http.Response('{"ip":"10.0.0.99"}', 200),
          },
        ),
      );
      c.listen(liveProvider, (_, _) {});
      await t.pump();
      expect(c.read(networkProvider), isNull);
      await t.pump(const Duration(seconds: 3));
      expect(c.read(networkProvider), isNotNull);
      c.dispose();
    });
  });

  group('who is watching', () {
    (ProviderContainer, List<FakeSse>, List<int>) asking(http.Response Function(int n) answer) {
      final asked = <int>[];
      final (c, streams) = withStreams(
        MockClient((r) async {
          if (r.url.path != '/api/whoami') return http.Response('nope', 404);
          asked.add(asked.length);
          return answer(asked.last);
        }),
      );
      return (c, streams, asked);
    }

    testWidgets('a failed answer is asked for again after each snapshot, until there is one', (t) async {
      final (c, streams, asked) = asking(
        (n) => n < 2 ? http.Response('down', 502) : http.Response('{"ip":"10.147.17.4","name":"alice-phone","id":"0000000003"}', 200),
      );
      await t.pump();
      expect(asked, hasLength(1));
      for (var i = 0; i < 4; i++) {
        streams.last.onSnapshot!(_snapshot);
        await t.pump();
      }
      expect(asked, hasLength(3));
      expect(c.read(networkProvider)!.me?.name, 'alice-phone');
      c.dispose();
    });

    testWidgets('one that fails after the data has arrived is not left to the next poll', (t) async {
      final (c, streams, asked) = asking(
        (n) => n == 0 ? http.Response('down', 502) : http.Response('{"ip":"10.147.17.4","id":"0000000003"}', 200),
      );
      // the stream is quicker
      await Future.microtask(() {});
      streams.last.onSnapshot!(_snapshot);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(asked, hasLength(2));
      expect(c.read(networkProvider)!.me?.name, 'alice-phone');
      c.dispose();
    });

    testWidgets('never answered: asked again a few times, then only with the data', (t) async {
      final (c, streams, asked) = asking((_) => http.Response('down', 502));
      await t.pump();
      streams.last.onSnapshot!(_snapshot);
      await t.pump(const Duration(minutes: 1));
      expect(asked.length, lessThan(8));
      expect(c.read(liveProvider).waitingForMe, isFalse);
      final n = asked.length;
      streams.last.onSnapshot!(_snapshot);
      await t.pump(const Duration(minutes: 1));
      expect(asked, hasLength(n + 1));
      c.dispose();
    });

    testWidgets('a visitor who is not a member is asked for once', (t) async {
      final (c, streams, asked) = asking((_) => http.Response('{"ip":"192.168.1.5"}', 200));
      await t.pump();
      for (var i = 0; i < 4; i++) {
        streams.last.onSnapshot!(_snapshot);
        await t.pump();
      }
      expect(asked, hasLength(1));
      expect(c.read(networkProvider)!.me, isNull);
      c.dispose();
    });

    testWidgets('the server did not know its members yet: found by the address', (t) async {
      final (c, streams, asked) = asking((_) => http.Response('{"ip":"10.147.17.4"}', 200));
      await t.pump();
      streams.last.onSnapshot!(_empty());
      streams.last.onSnapshot!(_snapshot);
      await t.pump();
      expect(asked, hasLength(1));
      expect(c.read(networkProvider)!.me?.name, 'alice-phone');
      c.dispose();
    });
  });

  test('you are the device with your id, whatever it and the others are called', () {
    NetworkView view(WhoAmI me) => NetworkView(
      Snapshot(
        networkId: 'n',
        networkName: 'n',
        nodes: const [
          NetNode(id: 'aaaaaaaaaa', name: 'pc', ips: ['10.0.0.2']),
          NetNode(id: 'bbbbbbbbbb', name: 'pc', ips: ['10.0.0.3']),
        ],
      ),
      me,
      0,
    );
    expect(view(const WhoAmI(ip: '10.0.0.3', id: 'bbbbbbbbbb')).me?.id, 'bbbbbbbbbb');
    // its address has changed since the page was opened
    expect(view(const WhoAmI(ip: '10.0.0.2', id: 'bbbbbbbbbb')).me?.id, 'bbbbbbbbbb');
    expect(view(const WhoAmI(ip: '10.0.0.9')).me, isNull);
  });
}

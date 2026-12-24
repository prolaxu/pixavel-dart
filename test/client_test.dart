import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

void main() {
  testWidgets('a known page opens in the first frame, also offline and in a new run', (tester) async {
    final cache = MemoryCache(), host = TestHost({'p': page(text('hi'))});
    await open(tester, host, client: PixavelClient(host, cache: cache));

    host
      ..offline = true
      ..calls.clear();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(inApp(PixavelClient(host, cache: cache), const PixavelPage('p')));
    expect(find.text('hi'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(host.calls, ['GET api/pixavel/manifest']);
  });

  testWidgets('a new version waits until the page opens again', (tester) async {
    final host = TestHost({'p': page(text('old'))});
    final client = await open(tester, host);
    host
      ..pages['p'] = page(text('new'))
      ..hash = 'v2';
    await client.sync();
    await tester.pumpAndSettle();
    expect(find.text('old'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, host, client: client);
    expect(find.text('new'), findsOneWidget);
  });

  testWidgets('an outdated page is better than none when the server is down', (tester) async {
    final host = TestHost({'p': page(text('old'))});
    final client = await open(tester, host);
    host.hash = 'v2';
    await client.sync();
    host.offline = true;
    await tester.pumpWidget(const SizedBox());
    await open(tester, host, client: client);
    expect(find.text('old'), findsOneWidget);
  });

  testWidgets('a page taken away is gone from the phone too', (tester) async {
    final cache = MemoryCache(), host = TestHost({'p': page(text('secret'))});
    final client = await open(tester, host, client: PixavelClient(host, cache: cache));
    host.pages.clear();
    await client.sync();
    expect(cache.read('pixavel//page/p'), isNull);

    await tester.pumpWidget(const SizedBox());
    await open(tester, host, client: client);
    expect(find.text('This page is not available.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('a cache that is broken or full does not stop anything', (tester) async {
    final host = TestHost({'p': page(text('hi'))});
    await open(tester, host, client: PixavelClient(host, cache: _BrokenCache()));
    expect(find.text('hi'), findsOneWidget);
    expect(tester.takeException(), isNotNull, reason: 'it is reported');
  });

  testWidgets('no connection, then one', (tester) async {
    final host = TestHost({'p': page(text('hi'))})..offline = true;
    await open(tester, host);
    expect(find.text('No internet connection.'), findsOneWidget);
    host.offline = false;
    await tap(tester, 'Try again');
    expect(find.text('hi'), findsOneWidget);
  });

  testWidgets('a page for a newer app says so', (tester) async {
    await open(
      tester,
      TestHost({
        'p': {...page(text('hi')), 'schema': 99},
      }),
    );
    expect(find.text('Update the app to open this page.'), findsOneWidget);
  });

  testWidgets('a page that makes no sense is reported and can be tried again', (tester) async {
    await open(
      tester,
      TestHost({
        'p': {'schema': 1, 'body': 'nonsense'},
      }),
    );
    expect(tester.takeException(), isNotNull);
    expect(find.text('Try again'), findsOneWidget);
  });

  test('opening one page twice at once fetches it once', () async {
    final host = TestHost({'p': page(text('hi'))}), client = PixavelClient(host);
    await Future.wait([client.load('p'), client.load('p')]);
    expect(host.calls, ['GET api/pixavel/manifest', 'GET api/pixavel/pages/p']);
  });

  group('shared state', () {
    const shared = {
      'shared': {
        'state': {'cart': <Object?>[], 'note': ''},
        'keep': ['cart'],
      },
    };

    test('only what is to be kept outlives the app, and only for its user', () async {
      final cache = MemoryCache(), host = TestHost({}, manifest: shared);
      final first = PixavelClient(host, cache: cache, user: 'asha');
      await first.sync();
      first.shared
        ..append('cart', {'id': 1})
        ..write('note', 'gone tomorrow');
      await Future<void>.delayed(Duration.zero);

      final next = PixavelClient(host, cache: cache, user: 'asha');
      expect(next.shared.read('cart'), [
        {'id': 1},
      ]);
      expect(next.shared.read('note'), '');

      final other = PixavelClient(host, cache: cache, user: 'bina');
      await other.sync();
      expect(other.shared.read('cart'), isEmpty);
    });

    test('a sync does not empty a cart', () async {
      final client = PixavelClient(TestHost({}, manifest: shared));
      await client.sync();
      client.shared.append('cart', {'id': 1});
      await client.sync();
      expect(client.shared.read('cart'), hasLength(1));
    });

    testWidgets('outlives the page', (tester) async {
      final host = TestHost({'p': page(node('field', model: 'shared.note'))}, manifest: shared);
      final client = await open(tester, host);
      await tester.enterText(find.byType(TextField), 'kept');
      await tester.pumpWidget(const SizedBox());
      await open(tester, host, client: client);
      expect(find.text('kept'), findsOneWidget);
    });
  });
}

class _BrokenCache implements PixavelCache {
  @override
  String? read(String key) => '{not json';

  @override
  void write(String key, String value) => throw StateError('disk full');

  @override
  void remove(String key) {}
}

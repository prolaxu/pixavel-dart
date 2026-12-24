import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

void main() {
  testWidgets('typing redraws only what reads that field', (tester) async {
    Map probe(String id, Object? text) => node('probe', props: {'id': id, 'text': text});
    final host = TestHost({
      'p': page(
        column([
          node('field', model: 'state.a'),
          probe('a', path('state.a')),
          probe('b', path('state.b')),
          probe('fixed', 'x'),
        ]),
        state: {'a': '', 'b': ''},
      ),
    });
    await open(tester, host);
    for (final text in ['1', '12', '123']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
    }
    expect(host.built, {'a': 4, 'b': 1, 'fixed': 1});
  });

  testWidgets('typing in one field does not rebuild the others, and a mended mistake goes away', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          for (final name in ['a', 'b'])
            node(
              'field',
              model: 'state.$name',
              props: {
                'label': name,
                'rules': ['required'],
              },
            ),
          button('go', [
            {'do': 'request', 'method': 'POST', 'url': 'api/x', 'validate': true},
          ]),
        ]),
        state: {'a': '', 'b': ''},
      ),
    });
    await open(tester, host);
    await tap(tester, 'go');
    expect(find.text('This is required.'), findsNWidgets(2));

    TextField field(String label) => tester.widget(find.widgetWithText(TextField, label));
    final before = field('b');
    await tester.enterText(find.widgetWithText(TextField, 'a'), 'x');
    await tester.pumpAndSettle();
    expect(find.text('This is required.'), findsOneWidget);
    expect(identical(field('b'), before), isTrue);
  });

  testWidgets('another id is another record, and the old answer is dropped', (tester) async {
    final answers = {'api/offers/1': Completer<UiResponse>(), 'api/offers/2': Completer<UiResponse>()};
    final host = TestHost({'offer': sample('offer')}, api: (_, path, _, _) => answers[path]!.future);
    final client = PixavelClient(host);
    UiResponse named(String name) => UiResponse(200, {
      'data': {'name': name},
    });
    Widget at(int id) => inApp(client, PixavelPage('offer', params: {'id': id}));

    await tester.pumpWidget(at(1));
    await tester.pump();
    await tester.pump();
    await tester.pumpWidget(at(2));
    await tester.pump();
    answers['api/offers/2']!.complete(named('Second'));
    await tester.pump();
    answers['api/offers/1']!.complete(named('First'));
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsWidgets);
    expect(find.text('First'), findsNothing);
  });

  testWidgets('a failed first load takes the page and can be retried; a later one is a toast', (tester) async {
    var status = 500;
    final host = TestHost(
      {
        'p': page(
          text(path('state.offer.name')),
          state: {'offer': null},
          onLoad: [
            {'do': 'request', 'method': 'GET', 'url': 'api/offer', 'into': 'state.offer', 'from': 'data'},
          ],
        ),
      },
      api: (_, _, _, _) => UiResponse(status, {
        'message': 'SQLSTATE secret',
        'data': {'name': 'Tihar'},
      }),
    );
    await open(tester, host);
    expect(find.text('Something went wrong.'), findsOneWidget);
    expect(find.textContaining('SQLSTATE'), findsNothing);

    status = 200;
    await tap(tester, 'Try again');
    expect(find.text('Tihar'), findsOneWidget);

    status = 500;
    await tester.fling(find.text('Tihar'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Tihar'), findsOneWidget);
    expect(host.toasts, ['Something went wrong.']);
  });

  testWidgets('wide pieces share a row, and long text in one does not overflow', (tester) async {
    for (final wide in [
      node('field', model: 'state.a'),
      node('date', model: 'state.a'),
      node('select', model: 'state.a', props: {'options': <Object?>[]}),
      node('toggle', model: 'state.a', props: {'label': 'On'}),
      node('tile', props: {'title': 'Tile'}),
      node('card', children: [text('Card')]),
      node('divider'),
      column([text('A very long line ' * 20)]),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        TestHost({
          'p': page(node('row', children: [wide, text('end')]), state: {'a': null}),
        }),
      );
      expect(tester.takeException(), isNull, reason: '${wide['type']} in a row');
      expect(find.text('end'), findsOneWidget);
    }
  });

  testWidgets('a hidden node leaves no gap', (tester) async {
    final host = TestHost({
      'p': page(
        node(
          'column',
          props: {'gap': 'lg'},
          children: [
            text('one'),
            {...text('hidden'), 'if': path('state.on')},
            text('two'),
          ],
        ),
        state: {'on': false},
      ),
    });
    await open(tester, host);
    final gap = tester.getTopLeft(find.text('two')).dy - tester.getBottomLeft(find.text('one')).dy;
    expect(gap, const PixavelTheme().space('lg'));
  });

  testWidgets('an unknown piece gives way to its fallback', (tester) async {
    await open(
      tester,
      TestHost({
        'p': page({...node('hologram'), 'fallback': text('A picture')}),
      }),
    );
    expect(find.text('A picture'), findsOneWidget);
  });

  testWidgets('a view fits in a screen the app draws itself', (tester) async {
    final host = TestHost({'p': page(text('inside'))});
    await tester.pumpWidget(
      inApp(PixavelClient(host), const Scaffold(body: Column(children: [Text('mine'), PixavelView('p')]))),
    );
    await tester.pumpAndSettle();
    expect(find.text('mine'), findsOneWidget);
    expect(find.text('inside'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('without a Pixavel above it, a page says what is missing', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PixavelPage('p')));
    expect('${tester.takeException()}', contains('Wrap the app in Pixavel'));
  });

  for (final every in [0, -5, 0.001, 'often']) {
    testWidgets('a page cannot reload every $every seconds', (tester) async {
      final host = TestHost({
        'p': page(text('here'))
          ..['every'] = every
          ..['onLoad'] = [
            {'do': 'request', 'method': 'GET', 'url': 'api/x', 'into': 'state.x'},
          ],
      }, api: (_, _, _, _) => const UiResponse(200, {'data': 1}));
      await open(tester, host);
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('here'), findsOneWidget);
      expect(host.apiCalls, hasLength(1));
    });
  }
}

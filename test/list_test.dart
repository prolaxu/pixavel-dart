import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

void main() {
  Map list({Map<String, Object?> props = const {}, Map? row}) => node(
    'list',
    props: {'url': 'api/x', 'perPage': 20, ...props},
    children: [
      row ?? node('probe', props: {'id': 'row', 'text': path('item.name')}),
    ],
  );
  List<Map> rows(int from, int to) => [
    for (var i = from; i < to; i++) {'id': i, 'name': 'row $i'},
  ];
  UiResponse answer(List<Map> rows, {int lastPage = 1}) => UiResponse(200, {
    'data': rows,
    'meta': {'last_page': lastPage},
  });

  testWidgets('only the rows on screen are built', (tester) async {
    final host = TestHost({'p': page(list())}, api: (_, _, _, _) => answer(rows(0, 500)));
    await open(tester, host);
    expect(host.built['row'], lessThan(60));
  });

  testWidgets('the next page comes while scrolling, and a row on both is shown once', (tester) async {
    final asked = <Object?>[];
    final host = TestHost(
      {'p': page(list())},
      api: (_, _, query, _) {
        asked.add(query!['page']);
        return query['page'] == 1 ? answer(rows(0, 20), lastPage: 2) : answer(rows(19, 25), lastPage: 2);
      },
    );
    await open(tester, host);
    await tester.scrollUntilVisible(find.text('row 24'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(asked, [1, 2]);
    expect(find.text('row 19'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('an API that ignores the page number is asked twice, not for ever', (tester) async {
    final host = TestHost({'p': page(list())}, api: (_, _, _, _) => answer(rows(0, 3), lastPage: 99));
    await open(tester, host);
    expect(host.apiCalls, hasLength(2));
    expect(find.text('row 0'), findsOneWidget);
  });

  testWidgets('a search waits for a pause, and a late answer to the old one is dropped', (tester) async {
    final answers = <String, Completer<UiResponse>>{};
    final host = TestHost({
      'p': page(
        column([
          node('field', model: 'state.q'),
          list(
            props: {
              'query': {'q': path('state.q')},
            },
          ),
        ]),
        state: {'q': ''},
      ),
    }, api: (_, _, query, _) => (answers['${query!['q']}'] = Completer()).future);
    final client = PixavelClient(host);
    await tester.pumpWidget(inApp(client, const PixavelPage('p')));
    await tester.pump();
    await tester.pump();

    for (final text in ['t', 'te', 'tea']) {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 400));
    expect(answers.keys, ['null', 'tea']);

    answers['tea']!.complete(
      answer([
        {'id': 1, 'name': 'Green tea'},
      ]),
    );
    await tester.pump();
    answers['null']!.complete(answer(rows(0, 3)));
    await tester.pumpAndSettle();
    expect(find.text('Green tea'), findsOneWidget);
    expect(find.text('row 0'), findsNothing);
  });

  testWidgets('a failure further down keeps the rows and offers another try', (tester) async {
    var broken = true;
    final host = TestHost(
      {'p': page(list())},
      api: (_, _, query, _) {
        if (query!['page'] == 1) return answer(rows(0, 3), lastPage: 2);
        return broken ? const UiResponse(0) : answer(rows(3, 5), lastPage: 2);
      },
    );
    await open(tester, host);
    expect(find.text('row 0'), findsOneWidget);
    expect(find.text('No internet connection.'), findsOneWidget);
    expect(host.apiCalls, hasLength(2), reason: 'no retry without being asked');
    broken = false;
    await tap(tester, 'Try again');
    expect(find.text('row 4'), findsOneWidget);
  });

  testWidgets('nothing found', (tester) async {
    await open(tester, TestHost({'p': page(list())}, api: (_, _, _, _) => answer([])));
    expect(find.text('Nothing here yet.'), findsOneWidget);
  });

  testWidgets('a half full line of a grid is filled by the next page', (tester) async {
    final host = TestHost(
      {
        'p': page(list(props: {'columns': 2})),
      },
      api: (_, _, query, _) => query!['page'] == 1 ? answer(rows(0, 3), lastPage: 2) : answer(rows(3, 4), lastPage: 2),
    );
    await open(tester, host);
    expect(tester.getTopLeft(find.text('row 3')).dy, tester.getTopLeft(find.text('row 2')).dy);
  });

  testWidgets('refresh reloads the list with that id', (tester) async {
    var n = 0;
    final host = TestHost(
      {
        'p': page(
          column([
            button('again', [
              {'do': 'refresh', 'list': 'offers'},
            ]),
            list(props: {'id': 'offers'}),
          ]),
        ),
      },
      api: (_, _, _, _) => answer([
        {'id': 1, 'name': 'take ${++n}'},
      ]),
    );
    await open(tester, host);
    await tap(tester, 'again');
    expect(find.text('take 2'), findsOneWidget);
    expect(find.text('take 1'), findsNothing);
  });

  test('the ways an API says there is more', () {
    bool more(Object? body) => TestHost({}).readRows(body, 1, 2).more;
    final two = rows(0, 2);
    expect(more(two), false);
    expect(more({'data': two, 'last_page': 2}), true);
    expect(
      more({
        'data': two,
        'meta': {'last_page': 1},
      }),
      false,
    );
    expect(
      more({
        'data': two,
        'links': {'next': 'x'},
        'meta': {'current_page': 1},
      }),
      true,
    );
    expect(more({'data': two, 'next_page_url': null}), false);
    expect(more({'data': two}), true);
    expect(more({'data': rows(0, 1)}), false);
    expect(more(null), false);
    expect(more({'data': null}), false);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

void main() {
  const columns = [
    {'label': 'Name', 'sort': 'name'},
    {'label': 'Price', 'sort': 'price', 'align': 'end'},
    {'label': 'Stock', 'width': 200},
    {'label': 'Place', 'width': 200},
  ];
  Map table(Map<String, Object?> props, {Object? model, List<Map> tap = const []}) => node(
    'table',
    props: {'columns': columns, ...props},
    children: [
      node('probe', props: {'id': 'name', 'text': path('item.name')}),
      text(path('item.price')),
      text('some'),
      node(
        'button',
        props: {'label': 'Move'},
        on: {
          'tap': [
            {
              'do': 'toast',
              'message': {
                r'$t': ['move ', path('item.name')],
              },
            },
          ],
        },
      ),
    ],
    model: model,
    on: {'tap': tap},
  );
  List<Map> rows(int from, int to) => [
    for (var i = from; i < to; i++) {'id': i, 'name': 'row $i', 'price': i * 10},
  ];
  UiResponse answer(List<Map> rows, {int lastPage = 1}) => UiResponse(200, {
    'data': rows,
    'meta': {'last_page': lastPage},
  });
  void size(WidgetTester tester, double width, [double height = 800]) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  double left(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dx;

  testWidgets('only the rows on screen are built, and the next page comes while scrolling', (tester) async {
    final asked = <Object?>[];
    final host = TestHost(
      {
        'p': page(table({'url': 'api/x', 'perPage': 100})),
      },
      api: (_, _, query, _) {
        asked.add(query!['page']);
        return query['page'] == 1 ? answer(rows(0, 100), lastPage: 2) : answer(rows(100, 130), lastPage: 2);
      },
    );
    await open(tester, host);
    expect(host.built['name'], lessThan(40));
    final down = find.descendant(
      of: find.byWidgetPredicate((widget) => widget is ScrollView && widget.scrollDirection == Axis.vertical),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(find.text('row 129'), 600, scrollable: down.first);
    expect(asked, [1, 2]);
    expect(find.text('Name'), findsOneWidget, reason: 'the headings stay');
  });

  testWidgets('sideways, the first column stays and hides what passes below it', (tester) async {
    size(tester, 500);
    final host = TestHost({
      'p': page(
        table(
          {'url': 'api/x'},
          tap: [
            {
              'do': 'toast',
              'message': {
                r'$t': ['row ', path('item.id')],
              },
            },
          ],
        ),
      ),
    }, api: (_, _, _, _) => answer(rows(0, 3)));
    await open(tester, host);
    final name = left(tester, 'row 1'), heading = left(tester, 'Name'), price = left(tester, 'Price');
    host.built.clear();
    await tester.drag(find.text('row 1'), const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(left(tester, 'row 1'), name);
    expect(left(tester, 'Name'), heading);
    expect(left(tester, 'Price'), lessThan(price - 50));
    expect(host.built, isEmpty, reason: 'scrolling paints and does not build');

    await tester.tapAt(tester.getCenter(find.text('row 1')));
    await tester.pumpAndSettle();
    expect(host.toasts, ['row 1'], reason: 'the row, and not a button hidden below its first cell');
    await tester.tap(find.text('Move').at(2));
    expect(host.toasts.last, 'move row 2');
  });

  testWidgets('from right to left it stays at the right', (tester) async {
    size(tester, 500);
    final host = TestHost({
      'p': page(table({'url': 'api/x'})),
    }, api: (_, _, _, _) => answer(rows(0, 3)));
    final client = PixavelClient(host);
    await tester.pumpWidget(
      inApp(client, const Directionality(textDirection: TextDirection.rtl, child: PixavelPage('p'))),
    );
    await tester.pumpAndSettle();
    final name = left(tester, 'row 1');
    expect(name, greaterThan(300));
    await tester.drag(find.text('row 1'), const Offset(250, 0));
    await tester.pumpAndSettle();
    expect(left(tester, 'row 1'), name);
  });

  testWidgets('a heading asks the server for an order: up, down, and none', (tester) async {
    final asked = <Object?>[];
    final host = TestHost(
      {
        'p': page(table({'url': 'api/x'})),
      },
      api: (_, _, query, _) {
        asked.add(query!['sort']);
        return answer(rows(0, 3));
      },
    );
    await open(tester, host);
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Price'));
      await tester.pumpAndSettle(const Duration(milliseconds: 400));
    }
    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(asked, [null, 'price', '-price', null]);
  });

  testWidgets('a list in state is sorted here: numbers by size, and the missing last', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          table(
            {'items': path('state.rows')},
            tap: [
              {
                'do': 'toast',
                'message': {
                  r'$t': [path('index')],
                },
              },
            ],
          ),
        ]),
        state: {
          'rows': [
            {'id': 1, 'name': 'b', 'price': 100},
            {'id': 2, 'name': 'C', 'price': null},
            {'id': 3, 'name': 'a', 'price': 9},
          ],
        },
      ),
    });
    await open(tester, host);
    List<String> order() {
      final names = ['a', 'b', 'C']
        ..sort((x, y) => tester.getTopLeft(find.text(x)).dy.compareTo(tester.getTopLeft(find.text(y)).dy));
      return names;
    }

    expect(order(), ['b', 'C', 'a']);
    await tap(tester, 'Price');
    expect(order(), ['a', 'b', 'C']);
    await tap(tester, 'a');
    expect(host.toasts, ['2'], reason: 'its place in state, and not on the screen');
    await tap(tester, 'Price');
    expect(order(), ['b', 'a', 'C']);
    await tap(tester, 'Name');
    expect(order(), ['a', 'b', 'C']);
  });

  testWidgets('choosing rows keeps their keys, also of rows that are not here now', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          table({'url': 'api/x'}, model: 'state.picked'),
          text({
            r'$t': [
              'picked ',
              path('state.picked.0'),
              ',',
              path('state.picked.1'),
              ',',
              path('state.picked.2'),
              ',',
              path('state.picked.3'),
            ],
          }),
        ]),
        state: {
          'picked': [77],
        },
      ),
    }, api: (_, _, _, _) => answer(rows(0, 3)));
    await open(tester, host);
    final boxes = find.byType(Checkbox);
    await tester.tap(boxes.at(2));
    await tester.pumpAndSettle();
    expect(find.text('picked 77,1,,'), findsOneWidget);
    expect(tester.widget<Checkbox>(boxes.first).value, isNull, reason: 'some, but not all');
    await tester.tap(boxes.first);
    await tester.pumpAndSettle();
    expect(find.text('picked 77,1,0,2'), findsOneWidget);
    await tester.tap(boxes.first);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(boxes.first).value, isFalse);
  });

  testWidgets('on a narrow phone every row is a card that can still be sorted and chosen', (tester) async {
    size(tester, 360);
    final asked = <Object?>[];
    final host = TestHost(
      {
        'p': page(table({'url': 'api/x'}, model: 'state.picked'), state: {'picked': <Object?>[]}),
      },
      api: (_, _, query, _) {
        asked.add(query!['sort']);
        return answer(rows(0, 3));
      },
    );
    await open(tester, host);
    expect(find.byType(Card), findsNWidgets(3));
    expect(find.text('Stock'), findsNWidgets(3));
    await tap(tester, 'Sort');
    await tester.tap(find.text('Price').last);
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(asked, [null, 'price']);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(tester.widgetList<Checkbox>(find.byType(Checkbox)).every((box) => box.value!), isTrue);
  });

  testWidgets('narrow: scroll keeps the columns', (tester) async {
    size(tester, 360);
    final host = TestHost({
      'p': page(table({'url': 'api/x', 'narrow': 'scroll'})),
    }, api: (_, _, _, _) => answer(rows(0, 3)));
    await open(tester, host);
    expect(find.byType(Card), findsNothing);
    expect(find.text('Name'), findsOneWidget);
  });

  testWidgets('nothing, a failure and a second try are shown in the middle of the screen', (tester) async {
    size(tester, 600);
    var fails = true;
    final host = TestHost({
      'p': page(table({'url': 'api/x'})),
    }, api: (_, _, _, _) => fails ? const UiResponse(500) : answer([]));
    await open(tester, host);
    final again = find.text(host.word(UiWord.retry));
    expect(tester.getCenter(again).dx, closeTo(300, 1));
    fails = false;
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(find.text(host.word(UiWord.nothing)), findsOneWidget);
  });

  testWidgets('the header scrolls away, the headings stay, and a tiny screen can hold them', (tester) async {
    final tall = Map<String, Object?>.of(table({'url': 'api/x'}).cast())
      ..['slots'] = {
        'header': [
          column([for (var i = 0; i < 12; i++) text('filter $i')]),
        ],
      };
    final host = TestHost({'p': page(tall)}, api: (_, _, _, _) => answer(rows(0, 60)));
    for (final width in [200.0, 600.0]) {
      size(tester, width, 200);
      await tester.pumpWidget(const SizedBox());
      await open(tester, host);
      expect(tester.takeException(), isNull);
      expect(find.text('filter 0'), findsOneWidget);
      final down = find.descendant(
        of: find.byWidgetPredicate((widget) => widget is ScrollView && widget.scrollDirection == Axis.vertical),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(find.text('row 9'), 150, scrollable: down.first);
      expect(find.text('filter 0').hitTestable(), findsNothing);
      if (width == 600) expect(find.text('Name').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('a long list in state is shown a part at a time, sorted as a whole', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          table({'items': path('state.rows')}),
        ]),
        state: {'rows': rows(0, 250)},
      ),
    });
    await open(tester, host);
    expect(host.built['name'], 100);
    await tap(tester, 'Show more (150)');
    expect(host.built['name'], 200, reason: 'the first ones are kept');
    await tap(tester, 'Show more (50)');
    expect(find.textContaining('Show more'), findsNothing);
    await tap(tester, 'Price');
    await tap(tester, 'Price');
    expect(tester.getTopLeft(find.text('row 249')).dy, lessThan(tester.getTopLeft(find.text('row 248')).dy));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/src/ui/fitted_row.dart';

import 'helpers.dart';

void main() {
  group('a row', () {
    Future<List<double>> widths(
      WidgetTester tester,
      double room,
      List<Widget> children, {
      TextDirection? direction,
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: direction ?? TextDirection.ltr,
          child: Center(
            child: SizedBox(
              width: room,
              child: FittedRow(children: children),
            ),
          ),
        ),
      );
      return [for (var i = 0; i < children.length; i++) tester.getSize(find.byKey(ValueKey(i))).width];
    }

    Widget box(int key, double width) => SizedBox(key: ValueKey(key), width: width, height: 10);
    Widget grow(int key) => Grow(child: SizedBox(key: ValueKey(key), height: 10));

    testWidgets('gives everyone their width while there is room', (tester) async {
      expect(await widths(tester, 300, [box(0, 50), box(1, 100)]), [50, 100]);
    });

    testWidgets('takes from the widest first', (tester) async {
      expect(await widths(tester, 300, [box(0, 50), box(1, 900), box(2, 200)]), [50, 125, 125]);
    });

    testWidgets('shares the rest, and keeps some for who grows', (tester) async {
      expect(await widths(tester, 300, [box(0, 100), grow(1), grow(2)]), [100, 100, 100]);
      expect(await widths(tester, 300, [box(0, 900), grow(1)]), [180, 120]);
    });

    testWidgets('runs the other way in a right to left language', (tester) async {
      await widths(tester, 300, [box(0, 50), box(1, 100)], direction: TextDirection.rtl);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey(0))).dx,
        greaterThan(tester.getTopLeft(find.byKey(const ValueKey(1))).dx),
      );
    });
  });

  testWidgets('entries that scroll sideways have their own width, or the one given', (tester) async {
    Map cards({double? width}) => page(
      node(
        'scroll',
        props: {'itemWidth': ?width},
        children: [
          node(
            'each',
            props: {'items': path('state.rows')},
            children: [
              node('card', children: [text(path('item'))]),
            ],
          ),
        ],
      ),
      state: {
        'rows': ['On the way', 'Delivered', 'Out for delivery', 'Returned to the sender'],
      },
    );
    final host = TestHost({'p': cards(), 'wide': cards(width: 270)});
    await open(tester, host);
    expect(tester.getSize(find.text('Delivered')).height, lessThan(30), reason: 'on one line');
    await tester.pumpWidget(const SizedBox());
    await open(tester, host, name: 'wide');
    expect(tester.getSize(find.byType(Card).first).width, 270);
    expect(tester.getSize(find.byType(Card).last).width, 270);
  });

  testWidgets('a tab is built when opened, and keeps what was typed', (tester) async {
    final host = TestHost({
      'p': page(
        node(
          'tabs',
          props: {
            'labels': ['One', 'Two'],
          },
          children: [
            node('field', model: 'state.a'),
            node('probe', props: {'id': 'two', 'text': 'second'}),
          ],
        ),
        state: {'a': ''},
      ),
    });
    await open(tester, host);
    expect(host.built['two'], isNull);
    await tester.enterText(find.byType(TextField), 'typed');
    await tap(tester, 'Two');
    expect(find.text('second'), findsOneWidget);
    expect(find.text('typed'), findsNothing);
    await tap(tester, 'One');
    expect(find.text('typed'), findsOneWidget);
  });

  testWidgets('only the row that changed is built again', (tester) async {
    final host = TestHost({
      'p': page(
        node(
          'each',
          props: {'items': path('state.rows')},
          children: [
            column([
              node(
                'field',
                model: {
                  r'$t': ['state.rows.', path('index'), '.qty'],
                },
              ),
              node('probe', props: {'id': 'row', 'text': path('item.qty')}),
            ]),
          ],
        ),
        state: {
          'rows': [
            for (var i = 0; i < 5; i++) {'qty': i},
          ],
        },
      ),
    });
    await open(tester, host);
    await tester.enterText(find.byType(TextField).at(3), '42');
    await tester.pump();
    expect(host.built['row'], 6);
    expect(find.text('42'), findsNWidgets(2));
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  Map home(Map body, {Map state = const {}}) => page(column([body]), state: state);
  Map slides(int count, {Object? every}) =>
      node('carousel', props: {'every': ?every}, children: [for (var i = 0; i < count; i++) text('slide $i')]);

  group('a carousel', () {
    testWidgets('turns by itself, starts over, and stops once it is touched', (tester) async {
      await open(tester, TestHost({'p': home(slides(3, every: 4))}));
      Future<void> wait() async {
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
      }

      expect(find.text('slide 0'), findsOneWidget);
      await wait();
      expect(find.text('slide 1'), findsOneWidget);
      await wait();
      await wait();
      expect(find.text('slide 0'), findsOneWidget);
      await tester.drag(find.text('slide 0'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('slide 1'), findsOneWidget);
      await wait();
      expect(find.text('slide 1'), findsOneWidget);
    });

    testWidgets('stands still for who asked their phone not to move, and for a silly time', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        disableAnimations: true,
      );
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(tester, TestHost({'p': home(slides(3, every: 4))}));
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('slide 0'), findsOneWidget);
    });

    testWidgets('every: 0 does not freeze the app', (tester) async {
      await open(tester, TestHost({'p': home(slides(3, every: 0))}));
      await tester.pump(const Duration(seconds: 9));
      expect(find.text('slide 0'), findsOneWidget);
    });

    testWidgets('shows a list in state, and one that gets shorter', (tester) async {
      await open(
        tester,
        TestHost({
          'p': home(
            column([
              node('carousel', props: {'items': path('state.offers')}, children: [text(path('item.title'))]),
              button('One', [
                {
                  'do': 'set',
                  'path': 'state.offers',
                  'value': [
                    {'title': 'only'},
                  ],
                },
              ]),
              button('None', [
                {'do': 'set', 'path': 'state.offers', 'value': <Object?>[]},
              ]),
            ]),
            state: {
              'offers': [
                {'title': 'tea'},
                {'title': 'cups'},
              ],
            },
          ),
        }),
      );
      await tester.drag(find.text('tea'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('cups'), findsOneWidget);
      await tap(tester, 'One');
      expect(find.text('only'), findsOneWidget);
      await tap(tester, 'None');
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('a slide that is too long is cut off and does not fail', (tester) async {
      await open(
        tester,
        TestHost({
          'p': home(
            node(
              'carousel',
              children: [
                column([for (var i = 0; i < 60; i++) text('line $i')]),
                node('cover', children: [for (var i = 0; i < 60; i++) text('word $i')]),
              ],
            ),
          ),
        }),
      );
      expect(tester.takeException(), isNull);
      await tester.drag(find.text('line 1'), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('a chart', () {
    Map chart(String kind, {Object? items, Map<String, String> series = const {'value': 'Sales'}}) => home(
      node('chart', props: {'kind': kind, 'items': path('state.rows'), 'label': 'label', 'series': series}),
      state: {
        'rows':
            items ??
            [
              {'label': 'May', 'value': 40, 'cost': 10},
              {'label': 'June', 'value': 25, 'cost': null},
              {'label': 'July', 'value': -5, 'cost': 30},
            ],
      },
    );

    for (final kind in ['column', 'line', 'bar', 'donut']) {
      testWidgets('$kind says its numbers to who cannot see it', (tester) async {
        final semantics = tester.ensureSemantics();
        await open(tester, TestHost({'p': chart(kind)}));
        expect(find.bySemanticsLabel(RegExp('May 40.*June 25.*July -5')), findsOneWidget);
        semantics.dispose();
      });

      testWidgets('$kind survives any numbers', (tester) async {
        final odd = <Object?>[
          <Object?>[],
          'no list',
          [
            for (var i = 0; i < 3; i++) {'label': null, 'value': null},
          ],
          [
            for (var i = 0; i < 3; i++) {'label': 'same', 'value': 0},
          ],
          [
            for (var i = 0; i < 3; i++) {'label': 'same', 'value': 7},
          ],
          [
            {'label': 'one', 'value': 1e300},
          ],
          [
            {'label': 'a', 'value': 1e-300},
            {'label': 'b', 'value': -1e300},
            {'label': 'c', 'value': 'x'},
          ],
          [
            {'label': 'a', 'value': 1e17},
            {'label': 'b', 'value': 1e17 + 32},
          ],
          [
            for (var i = 0; i < 2000; i++) {'label': 'a very long name for a thing $i', 'value': i % 7},
          ],
        ];
        for (final items in odd) {
          await tester.pumpWidget(const SizedBox());
          await open(tester, TestHost({'p': chart(kind, items: items)}));
          expect(tester.takeException(), isNull, reason: '$items'.substring(0, 2));
        }
      });
    }

    testWidgets('touching it tells the numbers of every series', (tester) async {
      await open(
        tester,
        TestHost({
          'p': chart('column', series: {'value': 'Sales', 'cost': 'Costs'}),
        }),
      );
      expect(find.text('Sales'), findsOneWidget, reason: 'two series need a legend');
      final box = tester.getRect(find.byType(CustomPaint).last);
      await tester.tapAt(Offset(box.left + 60, box.center.dy));
      await tester.pumpAndSettle();
      expect(find.text('May'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('a ring puts what is small together', (tester) async {
      await open(
        tester,
        TestHost({
          'p': chart(
            'donut',
            items: [
              for (var i = 1; i <= 9; i++) {'label': 'part $i', 'value': i},
            ],
          ),
        }),
      );
      expect(find.text('part 9'), findsOneWidget);
      expect(find.text('part 4'), findsNothing);
      expect(find.text('Other'), findsOneWidget);
      expect(find.text('10'), findsOneWidget, reason: '1 + 2 + 3 + 4');
      expect(find.text('45'), findsOneWidget);
    });
  });

  testWidgets('wide pieces fit where a width is asked for first: sideways and in a dialog', (tester) async {
    final wide = [
      node('carousel', children: [text('slide')]),
      for (final kind in ['column', 'line', 'bar', 'donut'])
        node(
          'chart',
          props: {
            'kind': kind,
            'items': path('state.rows'),
            'series': {'value': 'Sales'},
          },
        ),
      node(
        'table',
        props: {
          'items': path('state.rows'),
          'columns': [
            {'label': 'Name'},
          ],
        },
        children: [text(path('item.label'))],
      ),
      node('cover', children: [text('words')]),
    ];
    final host = TestHost({
      'p': page(
        column([
          for (final piece in wide) node('scroll', children: [piece, piece]),
          for (final piece in wide)
            node(
              'scroll',
              children: [
                node('card', children: [piece]),
              ],
            ),
          button('Open', [
            {'do': 'dialog', 'node': column(wide)},
          ]),
        ]),
        state: {
          'rows': [
            {'label': 'May', 'value': 40},
          ],
        },
      ),
    });
    await open(tester, host);
    expect(tester.takeException(), isNull);
    await tap(tester, 'Open');
    expect(tester.takeException(), isNull);
  });

  testWidgets('long buttons at the top and an empty small chart fit', (tester) async {
    final long = 'a very long label ' * 6;
    final definition = home(
      node('chart', props: {'items': path('state.rows'), 'height': 1}),
      state: {'rows': <Object?>[]},
    );
    await open(
      tester,
      TestHost({
        'p': {
          ...definition,
          'actions': [button(long, []), button(long, []), button('Ok', [])],
        },
      }),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Page'), findsOneWidget);
  });

  testWidgets('a footer that is higher than the screen scrolls', (tester) async {
    await open(
      tester,
      TestHost({
        'p': page(text('body'), footer: column([for (var i = 0; i < 80; i++) text('line $i')])),
      }),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('body').hitTestable(), findsOneWidget);
    await tester.scrollUntilVisible(find.text('line 79'), 300, scrollable: find.byType(Scrollable).last);
  });
}

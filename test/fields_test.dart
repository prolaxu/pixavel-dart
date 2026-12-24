import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';
import 'package:pixavel/src/app/plugin.dart';
import 'package:pixavel/src/ui/rules.dart';

import 'helpers.dart';

void main() {
  final host = TestHost({});

  test('rules', () {
    void check(List<String> rules, Object? value, {required bool ok}) =>
        expect(checkRules(UiRegistry(host), host, rules, value) == null, ok, reason: '$rules on "$value"');

    check(['required'], '  ', ok: false);
    check(['required'], 0, ok: true);
    check(['email'], '', ok: true);
    check(['email'], 'a@b', ok: false);
    check(['email'], 'a@b.co', ok: true);
    check(['min:3'], 'ab', ok: false);
    check(['max:2'], '👨‍👩‍👧👍', ok: true);
    check(['number', 'min:3'], '20', ok: true);
    check(['number', 'max:3'], '20', ok: false);
    check(['number'], 'x', ok: false);
    check(['a_new_rule'], 'x', ok: true);
  });

  testWidgets('a 422 finds its field, also when another has the same last name', (tester) async {
    final host = TestHost(
      {
        'p': page(
          column([
            node('field', model: 'state.form.bill.city', props: {'label': 'Bill'}),
            node('field', model: 'state.form.ship.city', props: {'label': 'Ship'}),
            button('go', [
              {'do': 'request', 'method': 'POST', 'url': 'api/x'},
            ]),
          ]),
          state: {'form': {}},
        ),
      },
      api: (_, _, _, _) => const UiResponse(422, {
        'errors': {
          'ship.city': ['Bad city'],
        },
      }),
    );
    await open(tester, host);
    await tap(tester, 'go');
    expect(
      find.descendant(of: find.widgetWithText(TextField, 'Ship'), matching: find.text('Bad city')),
      findsOneWidget,
    );
    expect(find.text('Bad city'), findsOneWidget);
  });

  Map options(int n) => {
    'options': [
      for (var i = 1; i <= n; i++) {'value': i, 'label': 'Option $i'},
    ],
  };

  testWidgets('a select shows what state says, and nothing for a value not on offer', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          node('select', model: 'state.v', props: options(3).cast()),
          button('gone', [
            {'do': 'set', 'path': 'state.v', 'value': 9},
          ]),
        ]),
        state: {'v': '1'},
      ),
    });
    await open(tester, host);
    await tap(tester, 'Option 1');
    await tap(tester, 'Option 3');
    expect(find.text('Option 3'), findsOneWidget);
    await tap(tester, 'gone');
    expect(find.textContaining('Option'), findsNothing);
  });

  testWidgets('a long select can be searched, and several can be chosen', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          node('select', model: 'state.v', props: {...options(5000), 'multiple': true, 'label': 'Pick'}),
          node(
            'probe',
            props: {
              'id': 'v',
              'text': op('count', [path('state.v')]),
            },
          ),
        ]),
        state: {'v': null},
      ),
    });
    await open(tester, host);
    await tap(tester, 'Pick');
    for (final n in ['4321', '17']) {
      await tester.enterText(find.widgetWithText(TextField, 'Search'), 'option $n');
      await tester.pump();
      await tester.tap(find.widgetWithText(ListTile, 'Option $n'));
      await tester.pump();
    }
    await tap(tester, 'Done');
    expect(find.text('Option 17, Option 4321'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a date is kept as a day and shown as the app shows it', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          node('date', model: 'state.due', props: {'label': 'Due', 'min': '2026-01-01', 'max': '2026-01-31'}),
          text(path('state.due')),
        ]),
        state: {'due': '2020-05-05'},
      ),
    });
    await open(tester, host);
    await tester.tap(find.text('5 May 2020'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'a day out of range must not stop the picker');
    await tester.tap(find.text('15'));
    await tap(tester, 'OK');
    expect(find.text('2026-01-15'), findsOneWidget);
    expect(find.text('15 Jan 2026'), findsOneWidget);
  });

  testWidgets('state set from outside shows in the field', (tester) async {
    final host = TestHost({
      'p': page(
        column([
          node('field', model: 'state.a'),
          button('clear', [
            {'do': 'set', 'path': 'state.a', 'value': ''},
          ]),
        ]),
        state: {'a': 5.0},
      ),
    });
    await open(tester, host);
    expect(find.widgetWithText(TextField, '5'), findsOneWidget);
    await tap(tester, 'clear');
    expect(find.widgetWithText(TextField, '5'), findsNothing);
  });
}

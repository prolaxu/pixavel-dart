import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

/// Whole forms: on a page, in popups, in steps, behind tabs, in rows, and all at once.
void main() {
  Map field(String model, {String? label, List rules = const [], Map<String, Object?> props = const {}}) =>
      node('field', model: model, props: {'label': label ?? model.split('.').last, 'rules': rules, ...props});
  Map set(String path, Object? value) => {'do': 'set', 'path': path, 'value': value};
  Map toast(Object? message) => {'do': 'toast', 'message': message};
  Map post({Object? body, List<Map> then = const [], Map<String, Object?> more = const {}}) => {
    'do': 'request',
    'method': 'POST',
    'url': 'api/x',
    'validate': true,
    'body': ?body,
    'then': then,
    ...more,
  };
  Finder box(String label) => find.widgetWithText(TextField, label);
  UiResponse ok(String _, String _, Map<String, dynamic>? _, Object? _) => const UiResponse(200, {'data': null});

  group('checking', () {
    testWidgets('goes to the first mistake, however far away', (tester) async {
      final host = TestHost({
        'p': page(
          column([
            field('state.a', rules: ['required']),
            for (var i = 0; i < 60; i++) field('state.f$i'),
            button('Save', [post()]),
          ]),
          state: {'a': ''},
        ),
      }, api: ok);
      await open(tester, host);
      await tester.ensureVisible(find.text('Save'));
      expect(box('a').hitTestable(), findsNothing);
      await tap(tester, 'Save');
      expect(box('a').hitTestable(), findsOneWidget);
      expect(find.text('This is required.'), findsOneWidget);
      expect(host.apiCalls, isEmpty);
    });

    testWidgets('opens the tab a mistake is behind, also one nobody opened', (tester) async {
      final host = TestHost({
        'p': page(
          column([
            node(
              'tabs',
              props: {
                'labels': ['One', 'Two', 'Three'],
              },
              children: [
                field('state.a'),
                text('nothing to fill in'),
                node(
                  'tabs',
                  props: {
                    'labels': ['In', 'Deep'],
                  },
                  children: [
                    text('x'),
                    field('state.b', rules: ['required']),
                  ],
                ),
              ],
            ),
            button('Save', [
              post(then: [toast('saved')]),
            ]),
          ]),
          state: {'a': '', 'b': ''},
        ),
      }, api: ok);
      await open(tester, host);
      await tap(tester, 'Save');
      expect(host.apiCalls, isEmpty);
      expect(box('b').hitTestable(), findsOneWidget);
      await tester.enterText(box('b'), 'x');
      await tap(tester, 'Save');
      expect(host.toasts, ['saved']);
    });

    testWidgets('every control can be required and complain', (tester) async {
      Map control(String type, [Map<String, Object?> props = const {}]) => node(
        type,
        model: 'state.$type',
        props: {
          'label': type,
          'rules': [type == 'check' || type == 'toggle' ? 'accepted' : 'required'],
          'options': [
            {'value': 1, 'label': '$type 1'},
          ],
          ...props,
        },
      );
      const types = ['field', 'select', 'chips', 'radio', 'date', 'time', 'file', 'lookup', 'check', 'toggle'];
      final host = TestHost({
        'p': page(
          column([
            for (final type in types) control(type),
            button('Save', [post()]),
          ]),
        ),
      }, api: ok);
      await open(tester, host);
      await tester.ensureVisible(find.text('Save'));
      await tap(tester, 'Save');
      expect(find.text('This is required.'), findsNWidgets(8));
      expect(find.text('This has to be accepted.'), findsNWidgets(2));
      await tester.ensureVisible(find.text('radio 1'));
      await tap(tester, 'radio 1');
      await tester.ensureVisible(find.text('check'));
      await tap(tester, 'check');
      expect(find.text('This is required.'), findsNWidgets(7), reason: 'mended, so said no more');
      expect(find.text('This has to be accepted.'), findsOneWidget);
    });

    testWidgets('rules may look at other fields, and come and go', (tester) async {
      final host = TestHost({
        'p': page(
          column([
            field('state.password'),
            field(
              'state.again',
              rules: [
                {
                  r'$t': ['same:', path('state.password')],
                },
              ],
            ),
            node('toggle', model: 'state.company', props: {'label': 'For a company'}),
            field(
              'state.vat',
              rules: [
                op('if', [path('state.company'), 'required', null]),
              ],
            ),
            button('Save', [
              post(then: [toast('saved')]),
            ]),
          ]),
          state: {'password': '', 'again': '', 'company': false, 'vat': ''},
        ),
      }, api: ok);
      await open(tester, host);
      await tester.enterText(box('password'), 'secret');
      await tester.enterText(box('again'), 'secre');
      await tap(tester, 'Save');
      expect(find.text('The two are not the same.'), findsOneWidget);
      await tester.enterText(box('password'), 'secre');
      await tester.pump();
      expect(find.text('The two are not the same.'), findsNothing, reason: 'mended from the other side');
      await tap(tester, 'For a company');
      await tap(tester, 'Save');
      expect(find.text('This is required.'), findsOneWidget);
      await tap(tester, 'For a company');
      await tap(tester, 'Save');
      expect(host.toasts, ['saved']);
    });

    testWidgets('a field that is off or hidden is not checked', (tester) async {
      final host = TestHost({
        'p': page(
          column([
            field('state.a', rules: ['required'], props: {'disabled': true}),
            node(
              'field',
              model: 'state.b',
              props: {
                'rules': ['required'],
              },
              condition: path('state.no'),
            ),
            button('Save', [
              post(then: [toast('saved')]),
            ]),
          ]),
          state: {'a': '', 'b': '', 'no': false},
        ),
      }, api: ok);
      await open(tester, host);
      await tap(tester, 'Save');
      expect(host.toasts, ['saved']);
    });

    testWidgets('the page has the last word on what is said', (tester) async {
      final host = TestHost({
        'p': page(
          column([
            field(
              'state.a',
              rules: ['min:3'],
              props: {
                'messages': {'min': 'Too short for a name.'},
              },
            ),
            field('state.b', rules: ['number', 'max:5']),
            button('Save', [post()]),
          ]),
          state: {'a': 'x', 'b': '6'},
        ),
      });
      await open(tester, host);
      await tap(tester, 'Save');
      expect(find.text('Too short for a name.'), findsOneWidget);
      expect(find.text('At most 5.'), findsOneWidget);
    });
  });

  group('rows', () {
    Map rows({List state = const [], List<Map> extra = const [], String? gap}) => page(
      column([
        node(
          'each',
          props: {'items': path('state.form.rows'), 'gap': ?gap},
          children: [
            column([
              node(
                'field',
                model: {
                  r'$t': ['state.form.rows.', path('index'), '.name'],
                },
                props: {
                  'label': {
                    r'$t': ['Row ', path('index')],
                  },
                  'rules': ['required'],
                },
              ),
              for (final (label, action, by) in [('Drop', 'remove', null), ('Down', 'move', 1)])
                button('placeholder', [])..addAll({
                  'props': {
                    'label': {
                      r'$t': ['$label ', path('index')],
                    },
                  },
                  'on': {
                    'tap': [
                      {'do': action, 'path': 'state.form.rows', 'index': path('index'), 'by': ?by},
                    ],
                  },
                }),
            ]),
          ],
        ),
        button('Save', [post(body: path('state.form'))]),
        ...extra,
      ]),
      state: {
        'form': {'rows': state},
      },
    );

    for (final gap in [null, 'md']) {
      testWidgets('a mistake moves with its row, with a gap of $gap', (tester) async {
        final host = TestHost({
          'p': rows(
            gap: gap,
            state: [
              {'name': 'a'},
              {'name': ''},
              {'name': 'c'},
            ],
          ),
        }, api: ok);
        await open(tester, host);
        await tap(tester, 'Save');
        Finder wrong(String label) => find.descendant(of: box(label), matching: find.text('This is required.'));
        expect(wrong('Row 1'), findsOneWidget);
        await tap(tester, 'Drop 0');
        expect(wrong('Row 0'), findsOneWidget);
        expect(find.text('This is required.'), findsOneWidget);
        await tap(tester, 'Down 0');
        expect(wrong('Row 1'), findsOneWidget);
        expect(find.descendant(of: box('Row 0'), matching: find.text('c')), findsOneWidget);
        expect(find.text('This is required.'), findsOneWidget);
      });
    }

    testWidgets('so does what the server said', (tester) async {
      final host = TestHost(
        {
          'p': rows(
            state: [
              for (final n in 'abcd'.split('')) {'name': n},
            ],
          ),
        },
        api: (_, _, _, _) => const UiResponse(422, {
          'errors': {
            'rows.0.name': ['zero'],
            'rows.2.name': ['two'],
          },
        }),
      );
      await open(tester, host);
      await tap(tester, 'Save');
      Finder said(String label, String what) => find.descendant(of: box(label), matching: find.text(what));
      expect(said('Row 2', 'two'), findsOneWidget);
      await tap(tester, 'Drop 0');
      expect(find.text('zero'), findsNothing);
      expect(said('Row 1', 'two'), findsOneWidget);
      await tap(tester, 'Down 1');
      expect(said('Row 2', 'two'), findsOneWidget);
    });

    testWidgets('the cursor stays in its row when one above goes', (tester) async {
      final host = TestHost({
        'p': rows(
          state: [
            {'name': 'a'},
            {'name': 'b'},
          ],
        ),
      }, api: ok);
      await open(tester, host);
      await tester.showKeyboard(box('Row 1'));
      await tap(tester, 'Drop 0');
      tester.testTextInput.enterText('bb');
      await tester.pump();
      expect(find.descendant(of: box('Row 0'), matching: find.text('bb')), findsOneWidget);
    });
  });

  group('popups', () {
    for (final kind in ['sheet', 'dialog']) {
      testWidgets('a $kind edits a copy: cancel keeps the old, save writes it back', (tester) async {
        final host = TestHost({
          'p': page(
            node(
              'each',
              props: {'items': path('state.rows')},
              children: [
                button('x', [
                  set('state.draft', path('item')),
                  {
                    'do': kind,
                    'title': 'Edit',
                    'confirmLeave': true,
                    'node': column([
                      field('state.draft.name', label: 'Name', rules: ['required']),
                      button('Cancel', [
                        {'do': 'back'},
                      ]),
                      button('Keep', [
                        {
                          'do': 'set',
                          'path': {
                            r'$t': ['state.rows.', path('index')],
                          },
                          'value': path('state.draft'),
                          'validate': true,
                          'then': [
                            {'do': 'back'},
                          ],
                        },
                      ]),
                    ]),
                  },
                ])..['props'] = {'label': path('item.name')},
              ],
            ),
            state: {
              'draft': null,
              'rows': [
                {'name': 'Asha', 'id': 1},
                {'name': 'Bina', 'id': 2},
              ],
            },
          ),
        });
        await open(tester, host);
        await tap(tester, 'Bina');
        await tap(tester, 'Cancel');
        expect(box('Name'), findsNothing, reason: 'nothing was changed, so nothing is asked');

        await tap(tester, 'Bina');
        await tester.enterText(box('Name'), 'Bishnu');
        await tap(tester, 'Cancel');
        expect(find.text('Leave without saving?'), findsOneWidget);
        await tap(tester, 'Stay');
        expect(box('Name'), findsOneWidget);
        // Beside it, which is the easiest way to lose a form.
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        await tap(tester, 'Leave');
        expect(find.text('Bina'), findsOneWidget);

        await tap(tester, 'Bina');
        await tester.enterText(box('Name'), '');
        await tap(tester, 'Keep');
        expect(find.text('This is required.'), findsOneWidget);
        await tester.enterText(box('Name'), 'Bishnu');
        await tap(tester, 'Keep');
        expect(box('Name'), findsNothing);
        expect(find.text('Bishnu'), findsOneWidget);
        expect(find.text('Asha'), findsOneWidget);
      });
    }

    testWidgets('what the server said does not wait in it for the next time', (tester) async {
      final host = TestHost(
        {
          'p': page(
            column([
              field('state.form.name', label: 'Page name'),
              button('Save page', [post()]),
              button('Open', [
                {
                  'do': 'dialog',
                  'node': column([
                    field('state.draft.name', label: 'Name'),
                    button('Send', [post()]),
                    button('Close', [
                      {'do': 'back'},
                    ]),
                  ]),
                },
              ]),
            ]),
            state: {
              'form': {'name': ''},
              'draft': {'name': ''},
            },
          ),
        },
        api: (_, _, _, _) => const UiResponse(422, {
          'errors': {
            'name': ['Taken.'],
          },
        }),
      );
      await open(tester, host);
      await tap(tester, 'Save page');
      expect(find.text('Taken.'), findsOneWidget);
      await tap(tester, 'Open');
      expect(find.descendant(of: box('Name'), matching: find.text('Taken.')), findsNothing);
      await tap(tester, 'Send');
      expect(find.descendant(of: box('Name'), matching: find.text('Taken.')), findsOneWidget);
      await tap(tester, 'Close');
      expect(find.descendant(of: box('Page name'), matching: find.text('Taken.')), findsOneWidget);
      await tap(tester, 'Open');
      expect(find.descendant(of: box('Name'), matching: find.text('Taken.')), findsNothing);
    });

    testWidgets('a picker closed without choosing keeps the choice', (tester) async {
      final host = TestHost({
        'p': page(
          column([
            text(path('state.who')),
            button('Pick', [
              {
                'do': 'sheet',
                'into': 'state.who',
                'node': button('Bina', [
                  {'do': 'back', 'result': 'Bina!'},
                ]),
              },
            ]),
          ]),
          state: {'who': 'Asha!'},
        ),
      });
      await open(tester, host);
      await tap(tester, 'Pick');
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Asha!'), findsOneWidget);
      await tap(tester, 'Pick');
      await tap(tester, 'Bina');
      expect(find.text('Bina!'), findsOneWidget);
    });

    testWidgets('ten forms, one over the other', (tester) async {
      Map level(int i) => column([
        field('state.f$i', rules: ['required']),
        if (i < 10)
          button('Open $i', [
            {'do': i.isEven ? 'sheet' : 'dialog', 'node': level(i + 1)},
          ]),
        button('Save $i', [
          {
            ...set('state.done', i),
            'validate': true,
            'then': [
              toast('$i'),
              {'do': 'back'},
            ],
          },
        ]),
      ]);
      final host = TestHost({
        'p': page(level(0), state: {'done': null, for (var i = 0; i <= 10; i++) 'f$i': ''}),
      });
      await open(tester, host);
      for (var i = 0; i < 10; i++) {
        await tap(tester, 'Open $i');
      }
      for (var i = 10; i > 0; i--) {
        await tap(tester, 'Save $i');
        expect(find.text('This is required.'), findsOneWidget, reason: 'only the one on top is checked');
        await tester.enterText(box('f$i'), 'x');
        await tap(tester, 'Save $i');
      }
      expect(host.toasts, [for (var i = 10; i > 0; i--) '$i']);
      expect(box('f0'), findsOneWidget);
    });
  });

  group('leaving', () {
    Map form({bool asks = true}) => {
      ...page(
        column([
          field('state.a'),
          button('Save', [
            post(then: [toast('saved')]),
          ]),
        ]),
        state: {'a': ''},
      ),
      'confirmLeave': asks,
    };
    Map home(String to) => page(
      button('Go', [
        {'do': 'navigate', 'to': to},
      ]),
    );

    testWidgets('asks when something was typed and not saved', (tester) async {
      final host = TestHost({'p': home('form'), 'form': form()}, api: ok);
      await open(tester, host);
      await tap(tester, 'Go');
      await tester.enterText(box('a'), 'x');
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tap(tester, 'Stay');
      await tap(tester, 'Save');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Go'), findsOneWidget, reason: 'it was saved');

      await tap(tester, 'Go');
      await tester.enterText(box('a'), 'x');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'Leave');
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('a failed save is not a save', (tester) async {
      final host = TestHost({'p': home('form'), 'form': form()}, api: (_, _, _, _) => const UiResponse(500));
      await open(tester, host);
      await tap(tester, 'Go');
      await tester.enterText(box('a'), 'x');
      await tap(tester, 'Save');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Leave without saving?'), findsOneWidget);
    });

    testWidgets('a page that does not want it is just left', (tester) async {
      final host = TestHost({'p': home('form'), 'form': form(asks: false)}, api: ok);
      await open(tester, host);
      await tap(tester, 'Go');
      await tester.enterText(box('a'), 'x');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('a live page does not take back what is being typed', (tester) async {
      final host = TestHost(
        {
          'p': {
            ...page(
              field('state.form.name'),
              state: {'form': {}},
              onLoad: [
                {'do': 'request', 'method': 'GET', 'url': 'api/x', 'into': 'state.form', 'from': 'data'},
              ],
            ),
            'every': 5,
          },
        },
        api: (_, _, _, _) => const UiResponse(200, {
          'data': {'name': 'server'},
        }),
      );
      await open(tester, host);
      await tester.enterText(box('name'), 'mine');
      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('mine'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('steps', () {
    Map wizard({String? model, bool saves = false}) => page(
      node(
        'steps',
        model: model,
        props: {
          'labels': ['Who', 'Company', 'What', 'Check'],
          'done': 'Send',
          'loading': path('state.saving'),
        },
        children: [
          column([
            field('state.form.name', rules: ['required']),
            node('toggle', model: 'state.form.company', props: {'label': 'For a company'}),
          ]),
          {
            ...field('state.form.vat', rules: ['required']),
            'if': path('state.form.company'),
          },
          field('state.form.what', rules: ['required']),
          text({
            r'$t': ['Sure, ', path('state.form.name'), '?'],
          }),
        ],
        on: {
          'submit': [
            post(body: path('state.form'), then: [toast('sent')], more: {'loading': 'state.saving'}),
          ],
        },
      ),
      state: {
        'step': 1,
        'saving': false,
        'form': {'name': '', 'vat': '', 'what': '', 'company': false},
      },
    );

    testWidgets('each step is checked, and one that is hidden is left out', (tester) async {
      final host = TestHost({'p': wizard()}, api: ok);
      await open(tester, host);
      expect(find.text('Step 1 of 3'), findsNothing, reason: 'there is room for the bar');
      await tap(tester, 'Next');
      expect(find.text('This is required.'), findsOneWidget);
      await tester.enterText(box('name'), 'Asha');
      await tap(tester, 'Next');
      expect(box('what'), findsOneWidget);
      expect(find.text('This is required.'), findsNothing, reason: 'nobody tried this one yet');

      await tap(tester, 'Back');
      await tap(tester, 'For a company');
      await tap(tester, 'Next');
      expect(box('vat'), findsOneWidget);
      await tester.enterText(box('vat'), '1');
      await tap(tester, 'Next');
      await tester.enterText(box('what'), 'tea');
      await tap(tester, 'Next');
      expect(find.text('Sure, Asha?'), findsOneWidget);
      await tap(tester, 'Send');
      expect(host.toasts, ['sent']);
    });

    testWidgets('a mistake the server finds opens the step it is in', (tester) async {
      final host = TestHost(
        {'p': wizard(model: 'state.step')},
        api: (_, _, _, _) => const UiResponse(422, {
          'errors': {
            'name': ['Who is that?'],
          },
        }),
      );
      await open(tester, host);
      await tester.enterText(box('name'), 'Asha');
      await tap(tester, 'Next');
      await tester.enterText(box('what'), 'tea');
      await tap(tester, 'Next');
      await tap(tester, 'Send');
      expect(find.text('Who is that?').hitTestable(), findsOneWidget);
      expect(find.text('Asha').hitTestable(), findsOneWidget);
    });

    testWidgets('the phone\'s back button goes one step back, and then out', (tester) async {
      final host = TestHost({
        'p': page(
          button('Go', [
            {'do': 'navigate', 'to': 'w'},
          ]),
        ),
        'w': wizard(),
      }, api: ok);
      await open(tester, host);
      await tap(tester, 'Go');
      await tester.enterText(box('name'), 'Asha');
      await tap(tester, 'Next');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Asha').hitTestable(), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('done after the last step leaves the page, and not the step', (tester) async {
      final done = {
        ...page(
          node(
            'steps',
            props: {
              'labels': ['A', 'B'],
              'done': 'Send',
            },
            children: [text('a'), text('b')],
            on: {
              'submit': [
                post(
                  then: [
                    {'do': 'back'},
                  ],
                ),
              ],
            },
          ),
        ),
        'confirmLeave': true,
      };
      final host = TestHost({
        'p': page(
          button('Go', [
            {'do': 'navigate', 'to': 'w'},
          ]),
        ),
        'w': done,
      }, api: ok);
      await open(tester, host);
      await tap(tester, 'Go');
      await tap(tester, 'Next');
      await tap(tester, 'Send');
      expect(find.text('Go'), findsOneWidget);
    });

    testWidgets('fifty steps with a hundred fields', (tester) async {
      final host = TestHost({
        'p': page(
          node(
            'steps',
            props: {
              'labels': [for (var i = 0; i < 50; i++) 'Step $i'],
              'done': 'Send',
            },
            children: [
              for (var i = 0; i < 50; i++)
                column([
                  field('state.a$i', rules: ['required']),
                  field('state.b$i'),
                ]),
            ],
            on: {
              'submit': [
                post(then: [toast('sent')]),
              ],
            },
          ),
          state: {for (var i = 0; i < 50; i++) 'a$i': 'x'},
        ),
      }, api: ok);
      await open(tester, host);
      for (var i = 0; i < 49; i++) {
        await tap(tester, 'Next');
      }
      await tap(tester, 'Send');
      expect(host.toasts, ['sent']);
    });
  });

  group('requests', () {
    testWidgets('a slow answer to an older question does not win', (tester) async {
      final answers = <Completer<UiResponse>>[];
      final host = TestHost({
        'p': page(
          column([
            node(
              'chips',
              model: 'state.country',
              props: {
                'options': [
                  {'value': 'np', 'label': 'Nepal'},
                  {'value': 'in', 'label': 'India'},
                ],
              },
              on: {
                'change': [
                  set('state.city', null),
                  {
                    'do': 'request',
                    'method': 'GET',
                    'url': 'api/cities',
                    'into': 'state.cities',
                    'from': 'data',
                    'loading': 'state.busy',
                  },
                ],
              },
            ),
            node('chips', model: 'state.city', props: {'options': path('state.cities')}),
            text(op('if', [path('state.busy'), 'busy', 'idle'])),
          ]),
          state: {'country': null, 'city': null, 'cities': [], 'busy': false},
        ),
      }, api: (_, _, _, _) => (answers..add(Completer())).last.future);
      await open(tester, host);
      await tap(tester, 'Nepal');
      await tap(tester, 'India');
      UiResponse city(String name) => UiResponse(200, {
        'data': [
          {'value': name, 'label': name},
        ],
      });
      answers[1].complete(city('Delhi'));
      await tester.pumpAndSettle();
      expect(find.text('idle'), findsOneWidget);
      answers[0].complete(city('Pokhara'));
      await tester.pumpAndSettle();
      expect(find.text('Delhi'), findsOneWidget);
      expect(find.text('Pokhara'), findsNothing);
    });

    testWidgets('a lookup searches the server and keeps the record', (tester) async {
      final asked = <Map<String, dynamic>?>[];
      final host = TestHost(
        {
          'p': page(
            column([
              node(
                'lookup',
                model: 'state.who',
                props: {
                  'url': 'api/people',
                  'label': 'Who',
                  'title': 'name',
                  'subtitle': 'town',
                  'clearable': true,
                  'query': {'active': true},
                },
              ),
              text({
                r'$t': ['id ', path('state.who.id')],
              }),
            ]),
            state: {'who': null},
          ),
        },
        api: (_, _, query, _) {
          asked.add(query);
          final from = ((query!['page'] as int) - 1) * 20, search = query['search'];
          return UiResponse(200, {
            'data': [
              for (var i = from; i < from + 20; i++) {'id': i, 'name': 'Person $i$search', 'town': 'Town $i'},
            ],
            'meta': {'last_page': 3},
          });
        },
      );
      await open(tester, host);
      await tap(tester, 'Who');
      await tester.scrollUntilVisible(find.text('Person 45'), 300, scrollable: find.byType(Scrollable).last);
      await tester.enterText(find.widgetWithText(TextField, 'Search'), 'x');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(asked.last, {'active': '1', 'search': 'x', 'page': 1, 'per_page': 20});
      await tap(tester, 'Person 3x');
      expect(find.text('id 3'), findsOneWidget);
      expect(find.text('Person 3x'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('id '), findsOneWidget);
    });
  });

  testWidgets('an upload shows how far it is', (tester) async {
    final done = Completer<Object?>();
    late void Function(double) progress;
    final host = TestHost(
      {
        'p': page(
          node('file', model: 'state.file', props: {'label': 'Photo'}),
          state: {'file': null},
        ),
      },
      onNative: (name, args) {
        progress = args['progress'] as void Function(double);
        return done.future;
      },
    );
    await open(tester, host);
    await tester.tap(find.text('Add'));
    await tester.pump();
    for (final (share, text) in [(.456, '45%'), (7.0, '100%'), (double.nan, 'Add')]) {
      progress(share);
      await tester.pump();
      expect(find.text(text), findsOneWidget);
    }
    done.complete({'name': 'me.png'});
    await tester.pumpAndSettle();
    expect(find.text('me.png'), findsOneWidget);
    progress(.5);
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsNothing, reason: 'a late word about an upload that is over');
  });

  testWidgets('files are the app\'s to pick, and state\'s to keep', (tester) async {
    var n = 0;
    final host = TestHost(
      {
        'p': page(
          column([
            node(
              'file',
              model: 'state.files',
              props: {
                'label': 'Papers',
                'multiple': true,
                'rules': ['max:2'],
              },
            ),
            button('Save', [
              post(then: [toast('saved')]),
            ]),
          ]),
          state: {'files': []},
        ),
      },
      api: ok,
      onNative: (name, args) => ++n == 3 ? null : {'name': 'file$n.pdf', 'id': n},
    );
    await open(tester, host);
    for (var i = 0; i < 4; i++) {
      await tap(tester, 'Add');
    }
    expect(find.textContaining('.pdf'), findsNWidgets(3), reason: 'the third time nothing was picked');
    await tap(tester, 'Save');
    expect(find.text('Choose at most 2.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close).first);
    await tap(tester, 'Save');
    expect(host.toasts, ['saved']);
  });

  testWidgets('amounts are counted while typing', (tester) async {
    final total = op('sum', [path('state.lines'), 'qty', 'price']);
    final host = TestHost({
      'p': page(
        column([
          node(
            'each',
            props: {'items': path('state.lines')},
            children: [
              node(
                'field',
                model: {
                  r'$t': ['state.lines.', path('index'), '.qty'],
                },
                props: {
                  'label': {
                    r'$t': ['Qty ', path('index')],
                  },
                },
              ),
            ],
          ),
          text({
            r'$t': [
              'Total ',
              op('round', [
                op('mul', [total, 1.13]),
                2,
              ]),
            ],
          }),
          node('counter', model: 'state.n', props: {'max': 2}),
        ]),
        state: {
          'n': 1,
          'lines': [
            {'qty': 1, 'price': 0.1},
            {'qty': 1, 'price': 0.2},
          ],
        },
      ),
    });
    await open(tester, host);
    expect(find.text('Total 0.34'), findsOneWidget);
    await tester.enterText(box('Qty 1'), '3');
    await tester.pump();
    expect(find.text('Total 0.79'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(find.text('2'), findsOneWidget, reason: 'and no further');
  });

  testWidgets('enter on the keyboard sends', (tester) async {
    final host = TestHost({
      'p': page(
        node(
          'field',
          model: 'state.q',
          on: {
            'submit': [toast(path('event'))],
          },
        ),
        state: {'q': ''},
      ),
    });
    await open(tester, host);
    await tester.enterText(find.byType(TextField), 'tea');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(host.toasts, ['tea']);
  });
}

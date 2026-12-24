import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

/// What an app can add or replace.
void main() {
  testWidgets('a plugin adds a piece, a step, an operation, a rule, a format and an icon', (tester) async {
    final host = _Host({
      'p': page(
        column([
          node(
            'stars',
            props: {
              'count': op('double', [2]),
            },
          ),
          node(
            'field',
            model: 'state.a',
            props: {
              'rules': ['shout'],
            },
          ),
          text(op('format', [5, 'money'])),
          node('icon', props: {'name': 'rocket'}),
          button('go', [
            {
              'do': 'measure',
              'validate': true,
              'into': 'state.size',
              'then': [
                {
                  'do': 'toast',
                  'message': {
                    r'$t': ['It is ', path('event')],
                  },
                },
              ],
            },
          ]),
          text(path('state.size')),
        ]),
        state: {'a': 'quiet', 'size': null},
      ),
    });
    await open(tester, host);
    expect(find.text('****'), findsOneWidget);
    expect(find.text('Rs. 5'), findsOneWidget);
    expect(find.byIcon(Icons.rocket), findsOneWidget);

    await tap(tester, 'go');
    expect(find.text('Louder!'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'LOUD');
    await tap(tester, 'go');
    expect(find.text('42'), findsOneWidget);
    expect(host.toasts, ['It is 42']);
  });

  testWidgets('the app replaces a piece and a step, and can still use the original', (tester) async {
    final host = _Host({
      'p': page(
        button('go', [
          {'do': 'set', 'path': 'state.done', 'value': 1},
        ]),
        state: {'done': 0},
      ),
    });
    await open(tester, host);
    expect(find.byTooltip('ours'), findsOneWidget);
    await tap(tester, 'go');
    expect(host.log, ['set state.done']);
  });

  testWidgets('the app frames pages its own way, and a page may ask for something', (tester) async {
    final host = _Host({
      'p': {
        ...page(text('inside')),
        'options': {'frame': 'plain'},
      },
    });
    await open(tester, host);
    expect(find.text('framed plain'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
  });

  testWidgets('a step of the app that throws is reported, and its catch runs', (tester) async {
    final host = _Host({
      'p': page(
        button('go', [
          {
            'do': 'explode',
            'catch': [
              {'do': 'toast', 'message': 'caught'},
            ],
          },
          {'do': 'toast', 'message': 'not reached'},
        ]),
      ),
    });
    await open(tester, host);
    await tap(tester, 'go');
    expect(tester.takeException(), isStateError);
    expect(host.toasts, ['caught']);
  });

  testWidgets('a sheet with a list is a picker', (tester) async {
    final host = TestHost(
      {
        'p': page(
          column([
            button('pick', [
              {
                'do': 'sheet',
                'into': 'state.who',
                'node': node(
                  'list',
                  props: {'url': 'api/people'},
                  children: [
                    node(
                      'tile',
                      props: {'title': path('item.name')},
                      on: {
                        'tap': [
                          {'do': 'back', 'result': path('item')},
                        ],
                      },
                    ),
                  ],
                ),
              },
            ]),
            text({
              r'$t': ['Chose ', path('state.who.name')],
            }),
          ]),
          state: {'who': null},
        ),
      },
      api: (_, _, _, _) => const UiResponse(200, [
        {'id': 1, 'name': 'Asha'},
        {'id': 2, 'name': 'Bina'},
      ]),
    );
    await open(tester, host);
    await tap(tester, 'pick');
    await tap(tester, 'Bina');
    expect(find.text('Chose Bina'), findsOneWidget);
  });

  testWidgets('a live page loads again by itself, but not when nobody can see it', (tester) async {
    var n = 0;
    final host = TestHost({
      'p': {
        ...page(
          column([
            text(path('state.n')),
            button('away', [
              {'do': 'navigate', 'to': 'q'},
            ]),
          ]),
          state: {'n': 0},
          onLoad: [
            {'do': 'request', 'method': 'GET', 'url': 'api/n', 'into': 'state.n', 'from': 'data'},
          ],
        ),
        'every': 5,
      },
      'q': page(text('elsewhere')),
    }, api: (_, _, _, _) => UiResponse(200, {'data': ++n}));
    await open(tester, host);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);
    await tap(tester, 'away');
    await tester.pump(const Duration(seconds: 30));
    expect(n, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
    expect(n, 2);
  });

  testWidgets('a refresh keeps the place in a long list', (tester) async {
    var name = 'old';
    final host = TestHost(
      {
        'p': page(
          column([
            button('again', [
              {'do': 'refresh'},
            ]),
            node(
              'list',
              props: {'url': 'api/x', 'perPage': 20},
              children: [
                text({
                  r'$t': [path('item.name'), ' ', path('item.id')],
                }),
              ],
            ),
          ]),
        ),
      },
      api: (_, _, query, _) {
        final from = ((query!['page'] as int) - 1) * 20;
        return UiResponse(200, {
          'data': [
            for (var i = from; i < from + 20; i++) {'id': i, 'name': name},
          ],
          'meta': {'last_page': 5},
        });
      },
    );
    await open(tester, host);
    await tester.scrollUntilVisible(find.text('old 45'), 300, scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    name = 'new';
    await tap(tester, 'again');
    expect(find.text('new 45'), findsOneWidget);
    expect(find.textContaining('old'), findsNothing);
  });

  testWidgets('a list of values goes into an address the way PHP reads it', (tester) async {
    Map<String, dynamic>? asked;
    final host = TestHost(
      {
        'p': page(
          node(
            'list',
            props: {
              'url': 'api/x',
              'query': {'status': path('state.s'), 'late': true},
            },
            children: [text('x')],
          ),
          state: {
            's': ['a', 'b'],
          },
        ),
      },
      api: (_, _, query, _) {
        asked = query;
        return const UiResponse(200, <Object?>[]);
      },
    );
    await open(tester, host);
    expect(asked, containsPair('status[1]', 'b'));
    expect(asked, containsPair('late', '1'));
  });
}

class _Plugin extends PixavelPlugin {
  const _Plugin();

  @override
  Map<String, UiBuilder> get components => {
    'stars': (b) => Text('*' * (b.number('count') ?? 0).toInt()),
    'button': (_) => throw StateError('the host comes after its plugins'),
  };

  @override
  Map<String, UiActionHandler> get actions => {'measure': (_) async => 42, 'explode': (_) => throw StateError('boom')};

  @override
  Map<String, UiOperation> get operations => {'double': (args) => asNumber(args.first)! * 2};

  @override
  Map<String, UiRule> get rules => {'shout': (value, _) => value == value.toUpperCase() ? null : 'Louder!'};

  @override
  Map<String, UiFormat> get formats => {'money': (value) => 'Rs. ${asText(value)}'};

  @override
  Map<String, IconData> get icons => {'rocket': Icons.rocket};
}

class _Host extends TestHost {
  _Host(super.pages);

  final List<String> log = [];

  @override
  List<PixavelPlugin> get plugins => const [_Plugin()];

  @override
  Map<String, UiBuilder> get components => {'button': (b) => Tooltip(message: 'ours', child: b.builtIn())};

  @override
  Map<String, UiActionHandler> get actions => {
    'set': (call) {
      log.add('set ${call.text('path')}');
      return call.builtIn();
    },
  };

  @override
  Widget buildPage(BuildContext context, UiPageParts parts) => parts.options['frame'] == 'plain'
      ? Material(
          child: Column(
            children: [
              const Text('framed plain'),
              Expanded(child: ScrollingBody(parts)),
            ],
          ),
        )
      : super.buildPage(context, parts);
}

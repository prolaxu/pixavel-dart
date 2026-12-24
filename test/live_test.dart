import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

class LiveHost extends TestHost {
  LiveHost(super.pages, {super.api, super.manifest});

  final Map<String, StreamController<void>> topics = {};
  Map<String, dynamic>? heardWith;

  @override
  Stream<void> listen(String topic, Map<String, dynamic> live) {
    heardWith = live;
    return (topics[topic] ??= StreamController.broadcast()).stream;
  }

  void say(String topic) => topics[topic]!.add(null);
  bool isHeard(String topic) => topics[topic]?.hasListener ?? false;
}

Map listening(Map body, List<Object> listen, {List<Map> onLoad = const [], Map state = const {}}) => {
  ...page(body, onLoad: onLoad, state: state),
  'listen': listen,
};

void main() {
  const design = PixavelClient.pagesTopic;
  var total = 1;
  UiResponse api(String method, String path, Map? query, Object? body) => UiResponse(200, {'data': total});
  final load = [
    {'do': 'request', 'method': 'GET', 'url': 'api/total', 'into': 'state.total', 'from': 'data'},
  ];
  setUp(() => total = 1);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('a change is on screen at once, and many at a time are one request', (tester) async {
    final host = LiveHost(
      {
        'p': listening(
          text(path('state.total')),
          [
            {
              r'$t': ['orders.', path('params.id')],
            },
          ],
          onLoad: load,
          state: {'total': null},
        ),
      },
      api: api,
      manifest: {
        'live': {'key': 'k'},
      },
    );
    await open(tester, host, params: {'id': 7});
    expect(host.isHeard('orders.7'), isTrue);
    expect(host.heardWith, {'key': 'k'});

    total = 2;
    for (var i = 0; i < 20; i++) {
      host.say('orders.7');
    }
    await settle(tester);
    expect(find.text('2'), findsOneWidget);
    expect(host.apiCalls, hasLength(2));

    await tester.pumpWidget(const SizedBox());
    expect(host.isHeard('orders.7'), isFalse, reason: 'the page is gone');
    expect(host.isHeard(design), isFalse);
  });

  testWidgets('a page under another one waits until it is seen', (tester) async {
    final host = LiveHost({
      'p': listening(
        column([
          text(path('state.total')),
          button('Go', [
            {'do': 'navigate', 'to': 'q'},
          ]),
        ]),
        ['orders'],
        onLoad: load,
        state: {'total': null},
      ),
      'q': page(text('Other')),
    }, api: api);
    await open(tester, host);
    await tap(tester, 'Go');
    host.say('orders');
    total = 5;
    await tester.pump(const Duration(seconds: 5));
    expect(host.apiCalls, hasLength(1));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('5'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(host.apiCalls, hasLength(2), reason: 'and then it is done');
  });

  testWidgets('a new version of an open page is shown, where it was scrolled to', (tester) async {
    Map tall(String title) => page(
      column([
        for (var i = 0; i < 60; i++) text('$title $i'),
        button('Count', [
          {'do': 'set', 'path': 'state.n', 'value': 9},
        ]),
        text({
          r'$t': ['n is ', path('state.n')],
        }),
      ]),
      state: {'n': 1, 'm': 1},
    );
    final pages = {'p': tall('old')};
    final host = LiveHost(pages);
    await open(tester, host);
    await tap(tester, 'Count');
    final at = tester.getTopLeft(find.text('Count'));

    pages['p'] = tall('new');
    host
      ..hash = 'v2'
      ..say(design);
    await tester.pumpAndSettle();
    expect(find.text('new 3'), findsOneWidget);
    expect(find.text('n is 9'), findsOneWidget, reason: 'what was changed stays');
    expect(tester.getTopLeft(find.text('Count')), at);
  });

  Map form(String label) => page(
    node('field', model: 'state.name', props: {'label': label}),
    state: {'name': ''},
  );

  testWidgets('a form somebody is filling in is left alone', (tester) async {
    final pages = {'p': form('Name')};
    final host = LiveHost(pages);
    await open(tester, host);
    await tester.enterText(find.byType(TextField), 'Asha');
    pages['p'] = form('Full name');
    host
      ..hash = 'v2'
      ..say(design);
    await tester.pumpAndSettle();
    expect(find.text('Name'), findsOneWidget);
  });

  testWidgets('but not from whoever is writing it, who also sees that it is broken', (tester) async {
    final pages = <String, Map>{'p': form('Name')};
    final host = LiveHost(pages);
    await open(tester, host, client: PixavelClient(host, isPreview: true));
    await tester.enterText(find.byType(TextField), 'Asha');
    pages['p'] = form('Full name');
    host
      ..hash = 'v2'
      ..say(design);
    await tester.pumpAndSettle();
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);

    pages.remove('p');
    host.say(design);
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsNothing);

    pages['p'] = form('Back');
    host
      ..hash = 'v3'
      ..say(design);
    await tester.pumpAndSettle();
    expect(find.text('Back'), findsOneWidget);
  });

  testWidgets('a whole app gets its new tabs and title', (tester) async {
    Map<String, Object?> app(List<String> tabs) => {
      'app': {
        'title': 'Shop',
        'home': 'p',
        'tabs': [
          for (final tab in tabs) {'page': tab, 'label': 'Tab $tab', 'icon': 'home'},
        ],
      },
    };
    final host = LiveHost({'p': page(text('P')), 'q': page(text('Q'))}, manifest: app([]));
    await tester.pumpWidget(PixavelApp(client: PixavelClient(host)));
    await tester.pumpAndSettle();
    expect(find.text('Tab q'), findsNothing);
    host
      ..manifest = app(['p', 'q'])
      ..say(design);
    await tester.pumpAndSettle();
    expect(find.text('Tab q'), findsOneWidget);
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

void main() {
  const post = {'do': 'request', 'method': 'POST', 'url': 'api/x'};
  Map set(String path, Object? value) => {'do': 'set', 'path': path, 'value': value};
  Map done(List<Map> tap) =>
      page(column([button('go', tap), text(path('state.done'))]), state: {'done': '', 'saving': false});

  testWidgets('a failed request stops the steps after it and says why', (tester) async {
    final host = TestHost({
      'p': done([post, set('state.done', 'DONE')]),
    }, api: (_, _, _, _) => const UiResponse(409, {'message': 'Already sold'}));
    await open(tester, host);
    await tap(tester, 'go');
    expect(find.text('DONE'), findsNothing);
    expect(host.toasts, ['Already sold']);
  });

  testWidgets('catch takes over from the toast, and sees the answer', (tester) async {
    final host = TestHost({
      'p': done([
        {
          ...post,
          'catch': [set('state.done', path('event.message'))],
        },
      ]),
    }, api: (_, _, _, _) => const UiResponse(409, {'message': 'Already sold'}));
    await open(tester, host);
    await tap(tester, 'go');
    expect(find.text('Already sold'), findsOneWidget);
    expect(host.toasts, isEmpty);
  });

  testWidgets('a second tap does not send twice, and `loading` ends with a failure too', (tester) async {
    var answer = Completer<UiResponse>();
    final host = TestHost({
      'p': done([
        {...post, 'loading': 'state.saving'},
      ]),
    }, api: (_, _, _, _) => answer.future);
    await open(tester, host);
    await tester.tap(find.text('go'));
    await tester.tap(find.text('go'));
    answer.complete(const UiResponse(500));
    await tester.pumpAndSettle();
    expect(host.apiCalls, hasLength(1));

    answer = Completer()..complete(const UiResponse(200));
    await tap(tester, 'go');
    expect(host.apiCalls, hasLength(2));
  });

  testWidgets('an answer after the page is closed does nothing', (tester) async {
    final answer = Completer<UiResponse>();
    final host = TestHost({
      'p': done([
        {
          ...post,
          'then': [
            {'do': 'toast', 'message': 'Saved'},
            {'do': 'back'},
          ],
        },
      ]),
    }, api: (_, _, _, _) => answer.future);
    final client = await open(tester, host);
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pumpWidget(inApp(client, const Text('elsewhere')));
    answer.complete(const UiResponse(200));
    await tester.pumpAndSettle();
    expect(host.toasts, isEmpty);
    expect(find.text('elsewhere'), findsOneWidget);
  });

  testWidgets('shared state gets its answer even when the page is closed', (tester) async {
    final answer = Completer<UiResponse>();
    final host = TestHost({
      'p': done([
        {...post, 'into': 'shared.cart', 'from': 'data', 'loading': 'shared.busy'},
      ]),
    }, api: (_, _, _, _) => answer.future);
    final client = await open(tester, host);
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(client.shared.read('busy'), true);
    await tester.pumpWidget(inApp(client, const SizedBox()));
    answer.complete(const UiResponse(200, {'data': 3}));
    await tester.pumpAndSettle();
    expect(client.shared.read('cart'), 3);
    expect(client.shared.read('busy'), false);
  });

  testWidgets('a host that throws is a failed request', (tester) async {
    final host = TestHost({
      'p': done([post]),
    }, api: (_, _, _, _) => throw StateError('no json'));
    await open(tester, host);
    await tap(tester, 'go');
    expect(tester.takeException(), isStateError);
    expect(host.toasts, ['Something went wrong.']);
  });

  testWidgets('no means no', (tester) async {
    final host = TestHost({
      'p': done([
        {'do': 'confirm', 'title': 'Sure?'},
        set('state.done', 'DONE'),
      ]),
    });
    await open(tester, host);
    await tap(tester, 'go');
    await tap(tester, 'Cancel');
    expect(find.text('DONE'), findsNothing);
    await tap(tester, 'go');
    await tap(tester, 'Yes');
    expect(find.text('DONE'), findsOneWidget);
  });

  testWidgets('coming back from another page runs then', (tester) async {
    final host = TestHost({
      'p': done([
        {
          'do': 'navigate',
          'to': 'q',
          'params': {'id': 7},
          'then': [set('state.done', 'BACK')],
        },
      ]),
      'q': page(
        button('close', [
          {'do': 'back'},
        ]),
        title: {
          r'$t': ['No. ', path('params.id')],
        },
      ),
    });
    await open(tester, host);
    await tap(tester, 'go');
    expect(find.text('No. 7'), findsOneWidget);
    await tap(tester, 'close');
    expect(find.text('BACK'), findsOneWidget);
  });

  testWidgets('native keeps what the app gives back, and a throw ends it', (tester) async {
    final host = TestHost({
      'p': done([
        {'do': 'native', 'name': 'scan', 'args': {}, 'into': 'state.done'},
        {'do': 'native', 'name': 'explode', 'args': {}},
        {'do': 'toast', 'message': 'not reached'},
      ]),
    }, onNative: (name, _) => name == 'scan' ? 'QR-1' : throw StateError('no camera'));
    await open(tester, host);
    await tap(tester, 'go');
    expect(find.text('QR-1'), findsOneWidget);
    expect(tester.takeException(), isStateError);
    expect(host.toasts, ['Something went wrong.']);
  });

  testWidgets('an action from a newer server is passed over', (tester) async {
    final host = TestHost({
      'p': done([
        {'do': 'teleport'},
        set('state.done', 'DONE'),
      ]),
    });
    await open(tester, host);
    await tap(tester, 'go');
    expect(find.text('DONE'), findsOneWidget);
  });

  testWidgets('the default toast is a snack bar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => _PlainHost().toast(context, 'Saved', 'success'), child: const Text('go')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    expect(find.widgetWithText(SnackBar, 'Saved'), findsOneWidget);
  });
}

class _PlainHost extends PixavelHost {
  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async =>
      const UiResponse(0);
}

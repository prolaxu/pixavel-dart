import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An app that was there before, and shows one page of the server.
void main() {
  late List<String> asked;
  late PixavelKit kit;

  setUp(() async {
    asked = [];
    SharedPreferences.setMockInitialValues({});
    kit = await PixavelKit.open(
      'https://shop.test',
      vault: MemoryVault(),
      host: (server, session) => KitHost(
        server,
        session: session,
        client: MockClient((request) async {
          final what = request.url.path.split('/').last, token = request.headers['Authorization'];
          asked.add(token == null ? what : '$what $token');
          return http.Response(
            jsonEncode(
              what == 'manifest'
                  ? {
                      'schema': 1,
                      'pages': {'offers': '1', 'offer': '1', 'orders': '1', 'account': '1'},
                    }
                  : {
                      'schema': 1,
                      'title': 'Title of $what',
                      'body': {
                        'type': 'button',
                        'props': {'label': 'In $what'},
                        'on': {
                          'tap': [
                            {
                              'do': 'navigate',
                              'to': 'offer',
                              'params': {'id': 7},
                            },
                          ],
                        },
                      },
                    },
            ),
            200,
          );
        }),
      ),
    );
  });

  Future<void> pumpApp(WidgetTester tester, Widget Function() page) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page())),
            child: const Text('My own screen'),
          ),
        ),
      ),
    ),
  );

  testWidgets('one page is opened, and no other is loaded', (tester) async {
    await pumpApp(tester, () => kit.page('offers'));
    expect(asked, isEmpty, reason: 'nothing before somebody wants to see it');
    await tester.tap(find.text('My own screen'));
    await tester.pumpAndSettle();
    expect(find.text('Title of offers'), findsOneWidget);
    expect(asked, ['manifest', 'offers']);

    // It may lead to others, which are loaded then.
    await tester.tap(find.text('In offers'));
    await tester.pumpAndSettle();
    expect(find.text('Title of offer'), findsOneWidget);
    expect(asked, ['manifest', 'offers', 'offer']);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('My own screen'));
    await tester.pumpAndSettle();
    expect(find.text('Title of offers'), findsOneWidget);
    expect(asked, hasLength(3), reason: 'it knows them by now');
  });

  testWidgets('a view stands in a screen of the app, with its own token', (tester) async {
    await kit.session.signIn('abc', user: '7');
    await pumpApp(
      tester,
      () => Scaffold(
        appBar: AppBar(title: const Text('Mine')),
        body: kit.view('offers'),
      ),
    );
    await tester.tap(find.text('My own screen'));
    await tester.pumpAndSettle();
    expect(find.text('Mine'), findsOneWidget);
    expect(find.text('Title of offers'), findsNothing);
    expect(find.text('In offers'), findsOneWidget);
    expect(asked, ['manifest Bearer abc', 'offers Bearer abc']);

    // Somebody else sees nothing of theirs.
    await kit.session.signIn('def', user: '8');
    await tester.pumpAndSettle();
    expect(find.text('In offers'), findsOneWidget);
    expect(asked.skip(2), ['manifest Bearer def', 'offers Bearer def']);
  });
}

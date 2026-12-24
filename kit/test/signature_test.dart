import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a name is written, sent as a picture, and can be written again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sent = <http.Request>[];
    final host = KitHost(
      Uri.parse('https://shop.test'),
      client: MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('api/sign')) {
          sent.add(request);
          return http.Response('{"data": {"id": 5}}', 201);
        }
        return http.Response(
          jsonEncode(
            path.endsWith('manifest')
                ? {
                    'schema': 1,
                    'pages': {'p': '1'},
                  }
                : {
                    'schema': 1,
                    'title': 'T',
                    'state': {'name': null},
                    'body': {
                      'type': 'column',
                      'children': [
                        {
                          'type': 'signature',
                          'model': 'state.name',
                          'props': {'label': 'Your name', 'to': 'api/sign'},
                        },
                        {
                          'type': 'text',
                          'props': {
                            'text': {
                              r'$t': [
                                'id ',
                                {r'$': 'state.name.id'},
                              ],
                            },
                          },
                        },
                      ],
                    },
                  },
          ),
          200,
        );
      }),
    );
    await tester.pumpWidget(
      Pixavel(
        client: PixavelClient(host),
        child: const MaterialApp(home: PixavelPage('p')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    final done = find.widgetWithText(FilledButton, 'Done');
    expect(tester.widget<FilledButton>(done).onPressed, isNull, reason: 'nothing is written yet');

    final pad = find.descendant(of: find.byType(AlertDialog), matching: find.byType(CustomPaint)).first;
    await tester.dragFrom(tester.getCenter(pad), const Offset(60, 20));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(done);
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pumpAndSettle();
    expect(sent, hasLength(1));
    expect(latin1.decode(sent.single.bodyBytes), allOf(contains('signature.png'), contains('\x89PNG')));
    expect(find.text('id 5'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('id '), findsOneWidget);
  });
}

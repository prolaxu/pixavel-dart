import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

/// The pages in spec/samples are written by the server's tests. Here they are drawn.
void main() {
  testWidgets('offers: a list with a search', (tester) async {
    final host = TestHost(
      {'offers': sample('offers')},
      api: (_, _, _, _) => const UiResponse(200, {
        'data': [
          {'id': 1, 'name': 'Dashain Sale', 'status': 'open', 'ends_at': '2026-10-20', 'image': null},
        ],
        'meta': {'last_page': 1},
      }),
    );
    await open(tester, host, name: 'offers');
    expect(find.text('Dashain Sale'), findsOneWidget);
  });

  testWidgets('offer: one record', (tester) async {
    final host = TestHost(
      {'offer': sample('offer')},
      api: (_, _, _, _) => const UiResponse(200, {
        'data': {
          'id': 7,
          'name': 'Tihar',
          'ends_at': '2026-11-08',
          'kind': 'fixed',
          'vip': 1,
          'products': [
            {'name': 'Tea', 'qty': 2.0},
          ],
        },
      }),
    );
    await open(tester, host, name: 'offer', params: {'id': 7});
    expect(host.calls, contains('GET api/offers/7'));
    expect(find.text('Tea × 2'), findsOneWidget);
    expect(find.text('8 Nov 2026'), findsOneWidget);
  });

  testWidgets('offer-form: checks, a 422, then saved', (tester) async {
    var answers = 0;
    final host = TestHost(
      {'offer-form': sample('offer-form')},
      api: (_, _, _, _) => answers++ == 0
          ? const UiResponse(422, {
              'message': 'Bad',
              'errors': {
                'name': ['Taken'],
              },
            })
          : const UiResponse(200, {'data': {}}),
    );
    await open(tester, host, name: 'offer-form');

    await tap(tester, 'Save');
    expect(find.text('This is required.'), findsNWidgets(2));
    expect(host.apiCalls, isEmpty);

    await tester.enterText(find.byType(TextField).at(0), 'Tihar');
    await tester.enterText(find.byType(TextField).at(1), '5');
    await tap(tester, 'Save');
    expect(find.text('Taken'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Tihar 2');
    await tester.pumpAndSettle();
    expect(find.text('Taken'), findsNothing, reason: 'the complaint was about the old value');
    await tap(tester, 'Save');
    expect(host.apiCalls, hasLength(2));
  });

  testWidgets('order: rows, a sheet, a grid and shared state', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    final host = TestHost(
      {'order': sample('order')},
      manifest: {
        'shared': {
          'state': {
            'cart': <Object?>[],
            'customer': {'name': 'Asha'},
          },
        },
      },
      api: (_, _, _, _) => const UiResponse(200, [
        {'id': 1, 'name': 'Cup'},
        {'id': 2, 'name': 'Pot'},
        {'id': 3, 'name': 'Jug'},
      ]),
    );
    final client = await open(tester, host, name: 'order');
    expect(find.text('Order for Asha'), findsOneWidget);
    expect(find.text('Tea: hot'), findsOneWidget, reason: 'an inner each sees the outer entry');
    expect(tester.getTopLeft(find.text('Cup')).dy, tester.getTopLeft(find.text('Pot')).dy);

    await tap(tester, 'Add line');
    await tap(tester, 'Add');
    expect(find.text('This is required.'), findsOneWidget, reason: 'the sheet checks its own field only');

    await tester.enterText(find.widgetWithText(TextField, 'Product'), 'Milk');
    await tap(tester, 'Add');
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Milk'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Qty').last, '8');
    await tester.tap(find.text('Remove').first);
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsOneWidget);
    expect(find.text('8'), findsOneWidget, reason: 'the row that is left keeps its own number');

    await tap(tester, 'Pot');
    expect(client.shared.read('cart.0.name'), 'Pot');
    expect(find.text('Cart has something'), findsOneWidget);
  });

  testWidgets('account: every control, in steps', (tester) async {
    final host = TestHost(
      {'account': sample('account')},
      api: (_, path, _, _) => UiResponse(200, {
        'data': [
          {'id': 3, 'name': 'Pokhara', 'town': 'Lakeside'},
        ],
        'meta': {'last_page': 1},
      }),
    );
    await open(tester, host, name: 'account');
    Future<void> next(String label) async {
      await tester.ensureVisible(find.text(label));
      await tap(tester, label);
      await tester.pumpAndSettle();
    }

    await next('Next');
    expect(find.text('This is required.'), findsNWidgets(4), reason: 'name, password, born and branch');
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Asha');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'mountains');
    await tester.enterText(find.widgetWithText(TextField, 'Again'), 'mountain');
    await tester.pumpAndSettle();
    await next('Born');
    await tap(tester, 'OK');
    await next('Branch');
    await tap(tester, 'Pokhara');
    await next('Next');
    expect(find.text('These differ.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Again'), 'mountains');
    await next('For a company');
    await next('Next');
    expect(find.text('Asha first'), findsOneWidget);
    await next('Next');
    await next('Send');
    expect(find.text('This has to be accepted.').hitTestable(), findsOneWidget, reason: 'in a tab nobody opened');
    await next('All of this is true');
    await next('Send');
    expect(host.calls, contains('POST api/accounts'));
    expect(host.toasts, contains('Sent'));
  });

  testWidgets('dashboard: slides, charts and a table', (tester) async {
    final host = TestHost(
      {'dashboard': sample('dashboard')},
      api: (_, _, _, _) => const UiResponse(200, {
        'data': {
          'offers': [
            {'id': 1, 'title': 'Winter', 'text': 'Shawls', 'image': null},
          ],
          'months': [
            {'month': 'May', 'sales': 10, 'costs': 4},
          ],
          'parts': [
            {'name': 'Cash', 'share': 60},
          ],
          'stock': [
            {'id': 1, 'name': 'Tea', 'left': 4, 'status': 'low'},
            {'id': 2, 'name': 'Cups', 'left': 40, 'status': 'fine'},
          ],
        },
      }),
    );
    await open(tester, host, name: 'dashboard');
    for (final word in ['Winter', 'Sales', 'Costs', 'Cash', 'Tea', 'low']) {
      expect(find.text(word), findsWidgets, reason: word);
    }
    expect(tester.getTopLeft(find.text('Cups')).dy, lessThan(tester.getTopLeft(find.text('Tea')).dy));
  });

  testWidgets('login: a mistake is said, and nothing is sent', (tester) async {
    final host = TestHost({'login': sample('login')});
    await open(tester, host, name: 'login');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('This is required.'), findsNWidgets(2));
    expect(host.apiCalls, isEmpty);
  });

  testWidgets('contact, written the short way: filled, checked, refused and saved', (tester) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    final sent = <Object?>[];
    final host = TestHost(
      {'contact': sample('contact')},
      api: (method, path, query, body) {
        if (method == 'GET') {
          return const UiResponse(200, {
            'data': {
              'name': 'Asha', 'email': null, 'kind': 'person', 'vat_number': null, 'is_active': false, //
              'town_id': {'id': 4, 'name': 'Pokhara'},
            },
          });
        }
        sent.add(body);
        return sent.length == 1
            ? const UiResponse(422, {
                'message': 'Check the form.',
                'errors': {
                  'town_id': ['Not there any more.'],
                },
              })
            : const UiResponse(200, {'data': {}});
      },
    );
    await open(tester, host, name: 'contact', params: {'id': 7});
    expect(host.apiCalls, ['GET api/contacts/7']);
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Pokhara'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Vat number'), findsNothing);

    await tap(tester, 'Person');
    await tester.tap(find.text('Company').last);
    await tester.pumpAndSettle();
    await tap(tester, 'Save');
    expect(find.text('This is required.'), findsOneWidget, reason: 'the VAT number that has come up');
    expect(sent, isEmpty);
    await tester.enterText(find.widgetWithText(TextField, 'Vat number'), '612345678');
    await tap(tester, 'Save');
    expect(find.text('Not there any more.'), findsOneWidget, reason: 'the server says it about the name it was sent');
    expect(sent.single, {
      'name': 'Asha',
      'email': null,
      'kind': 'company',
      'vat_number': '612345678',
      'town_id': 4,
      'is_active': false,
      'id': 7, //
    });
    await tap(tester, 'Save');
    expect(host.toasts.last, 'Saved');
  });

  testWidgets('and the same page makes a new one', (tester) async {
    final host = TestHost({'contact': sample('contact')}, api: (_, _, _, _) => const UiResponse(200, {'data': {}}));
    await open(tester, host, name: 'contact');
    expect(host.apiCalls, isEmpty, reason: 'there is nothing to fill it with');
    expect(find.text('Delete'), findsNothing);
  });
}

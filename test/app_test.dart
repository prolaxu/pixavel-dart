import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

void main() {
  const app = {
    'title': 'Shop',
    'home': 'a',
    'theme': {'color': '#0F766E'},
    'tabs': [
      {'page': 'a', 'label': 'Aye', 'icon': 'home'},
      {'page': 'b', 'label': 'Bee', 'icon': 'no-such-icon'},
    ],
  };
  TestHost host({Map<String, Object?> app = app}) => TestHost(
    {
      'a': page(node('field', model: 'state.a'), state: {'a': ''}),
      'b': page(text('body b')),
    },
    manifest: {'app': app},
  );

  testWidgets('a tab is loaded when opened, and keeps its state', (tester) async {
    final server = host();
    await tester.pumpWidget(PixavelApp(client: PixavelClient(server)));
    await tester.pumpAndSettle();
    expect(server.calls, isNot(contains('GET api/pixavel/pages/b')));

    await tester.enterText(find.byType(TextField), 'typed');
    await tap(tester, 'Bee');
    expect(find.text('body b'), findsOneWidget);
    await tap(tester, 'Aye');
    expect(find.text('typed'), findsOneWidget);
  });

  testWidgets('without tabs the home page is the app', (tester) async {
    await tester.pumpWidget(PixavelApp(client: PixavelClient(host(app: {'title': 'Shop', 'home': 'b'}))));
    await tester.pumpAndSettle();
    expect(find.text('body b'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('first start without a connection', (tester) async {
    final server = host()..offline = true;
    await tester.pumpWidget(PixavelApp(client: PixavelClient(server)));
    await tester.pumpAndSettle();
    server.offline = false;
    await tap(tester, 'Try again');
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('another user starts from nothing', (tester) async {
    final server = host();
    await tester.pumpWidget(PixavelApp(client: PixavelClient(server, user: 'asha')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'private');
    await tester.pumpWidget(PixavelApp(client: PixavelClient(server, user: 'bina')));
    await tester.pumpAndSettle();
    expect(find.text('private'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });
}

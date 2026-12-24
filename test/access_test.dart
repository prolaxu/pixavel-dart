import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

/// For people who hear the screen, tap with a tremor or need large letters: the checks
/// Flutter has for it, on every sample page.
void main() {
  UiResponse api(String method, String path, Map<String, dynamic>? query, Object? body) {
    final row = {
      'id': 1, 'name': 'Tea', 'status': 'open', 'ends_at': '2026-10-20', 'kind': 'fixed', 'total': 5, 'price': 3, //
      'products': [
        {'name': 'Tea', 'qty': 2},
      ],
    };
    final isOne = RegExp(r'/\d+$').hasMatch(path);
    return UiResponse(200, {
      'data': isOne ? row : [row],
      'meta': {'last_page': 1},
    });
  }

  for (final name in ['offers', 'offer', 'offer-form', 'order', 'dashboard', 'login', 'contact']) {
    for (final letters in [1.0, 2.0]) {
      for (final brightness in Brightness.values) {
        testWidgets('$name, letters × $letters, ${brightness.name}', (tester) async {
          tester.view
            ..physicalSize = const Size(1200, 2400)
            ..devicePixelRatio = 3;
          tester.platformDispatcher
            ..textScaleFactorTestValue = letters
            ..platformBrightnessTestValue = brightness;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          final semantics = tester.ensureSemantics();
          final host = TestHost({name: sample(name)}, api: api);
          await tester.pumpWidget(
            Pixavel(
              client: PixavelClient(host),
              child: MaterialApp(
                theme: ThemeData.light(),
                darkTheme: ThemeData.dark(),
                home: PixavelPage(name, params: const {'id': 7}),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(Theme.of(tester.element(find.byType(Scaffold).first)).brightness, brightness);
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          semantics.dispose();
        });
      }
    }
  }
}

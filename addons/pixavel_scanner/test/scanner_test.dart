import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pixavel/pixavel.dart';
import 'package:pixavel_scanner/pixavel_scanner.dart';

class AddonHost extends PixavelHost {
  AddonHost(this.body, this.plugins, {this.state = const {}});
  final Map body;
  final Map state;
  @override
  final List<PixavelPlugin> plugins;
  final sent = <String>[];
  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async =>
      path.endsWith('manifest')
      ? const UiResponse(200, {
          'schema': 1,
          'pages': {'p': '1'},
        })
      : path.contains('pages/')
      ? UiResponse(200, {
          'schema': 1,
          'title': 'T',
          'state': state,
          'body': {
            'type': 'column',
            'children': [
              this.body,
              {
                'type': 'text',
                'props': {
                  'text': {r'$': 'state.out'},
                },
              },
            ],
          },
        })
      : const UiResponse(200, {'data': {}});
  @override
  Future<Map<String, Object?>?> upload(
    BuildContext context,
    UiFile file, {
    String? to,
    void Function(double done)? progress,
  }) async {
    final bytes = await file.read().expand((part) => part).toList();
    sent.add('$to ${bytes.length == file.length} ${bytes.length}');
    progress?.call(.5);
    return {'name': file.name, 'id': sent.length};
  }
}

Future<AddonHost> show(WidgetTester tester, Map body, PixavelPlugin plugin, {Map state = const {}}) async {
  final host = AddonHost(body, [plugin], state: {'out': '', ...state});
  await tester.pumpWidget(
    Pixavel(
      client: PixavelClient(host),
      child: const MaterialApp(home: PixavelPage('p')),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  return host;
}

void main() {
  testWidgets('the code goes where the page says, and without one nothing does', (tester) async {
    String? code = '9771234567003';
    List<BarcodeFormat>? asked;
    final plugin = PixavelScanner(
      open: (context, kinds) async {
        asked = kinds;
        return code;
      },
    );
    await show(
      tester,
      {
        'type': 'button',
        'props': {'label': 'Scan'},
        'on': {
          'tap': [
            {
              'do': 'scan',
              'kinds': ['ean13', 'nonsense'],
              'into': 'state.sku',
            },
            {
              'do': 'set',
              'path': 'state.out',
              'value': {
                r'$t': [
                  'sku ',
                  {r'$': 'state.sku'},
                ],
              },
            },
          ],
        },
      },
      plugin,
      state: {'sku': ''},
    );
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(asked, [BarcodeFormat.ean13]);
    expect(find.text('sku 9771234567003'), findsOneWidget);
    code = null;
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
    expect(find.text('sku 9771234567003'), findsOneWidget);
  });
}

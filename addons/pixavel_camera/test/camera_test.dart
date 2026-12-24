import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:pixavel/pixavel.dart';
import 'package:pixavel_camera/pixavel_camera.dart';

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

final png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class FakeCamera extends ImagePickerPlatform {
  final asked = <String>[];
  Object? refuses;
  bool isCancelled = false;
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    asked.add('${source.name} ${options.maxWidth}');
    if (refuses case final error?) throw error;
    return isCancelled ? null : XFile.fromData(png, name: 'a.png');
  }
}

void main() {
  late FakeCamera camera;
  setUp(() => ImagePickerPlatform.instance = camera = FakeCamera());
  final photo = {
    'type': 'photo',
    'model': 'state.photo',
    'props': {'label': 'Receipt', 'to': 'api/receipts'},
  };

  testWidgets('a photo is taken, sent, shown and taken away again', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final host = await show(tester, photo, const PixavelCamera(), state: {'photo': null});
    await tester.tap(find.text('Take a photo'));
    await tester.pumpAndSettle();
    expect(camera.asked, ['camera 2000.0']);
    expect(host.sent, ['api/receipts true ${png.length}']);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Take a photo'), findsNothing, reason: 'one is enough');
    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Take a photo'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('nothing happens without one, and a camera that is not allowed is said', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final host = await show(tester, photo, const PixavelCamera(), state: {'photo': null});
    camera.isCancelled = true;
    await tester.tap(find.text('Choose a photo'));
    await tester.pumpAndSettle();
    camera.refuses = StateError('camera_access_denied');
    await tester.tap(find.text('Take a photo'));
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Something went wrong.'), findsOneWidget);
    expect(host.sent, isEmpty);
    debugDefaultTargetPlatformOverride = null;
  });
}

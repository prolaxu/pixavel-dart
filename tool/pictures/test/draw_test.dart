import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';
import 'package:pixavel_camera/pixavel_camera.dart';
import 'package:pixavel_kit/pixavel_kit.dart';
import 'package:pixavel_maps/pixavel_maps.dart';

/// Answers with what the example was given.
class ExampleHost extends PixavelHost {
  ExampleHost(this.example);
  final Map example;

  @override
  Map<String, UiBuilder> get components => const {'signature': SignatureInput.new};

  @override
  List<PixavelPlugin> get plugins => [const PixavelCamera(), PixavelMaps(appId: 'docs', tileProvider: _Tiles.new)];

  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    if (path.endsWith('manifest')) {
      return UiResponse(200, {
        'schema': 1,
        'app': {'title': 'Docs', 'shared': example['shared'] ?? const {}},
        'pages': {'example': '1'},
      });
    }
    if (path.contains('pages/')) return UiResponse(200, example['page']);
    final found = (example['api'] as Map?)?[path.replaceFirst(RegExp('^/'), '')];
    return found == null ? const UiResponse(404, {}) : UiResponse(200, {'data': found});
  }
}

/// Streets that are none, as a map must not come from somebody's server for this.
class _Tiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(_tile);
}

late final Uint8List _tile;
final _photos = <Uint8List>[];

Future<Uint8List> _draw(int width, int height, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final image = await recorder.endRecording().toImage(width, height);
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

/// Every address is one of a few pictures.
class _Web extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client();
}

class _Client implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _Request(_photos[url.path.hashCode % _photos.length]);
}

class _Request implements HttpClientRequest {
  _Request(this.bytes);
  final List<int> bytes;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  HttpHeaders get headers => _Headers();
  @override
  Future<HttpClientResponse> close() async => _Response(bytes);
}

class _Headers implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.bytes);
  final List<int> bytes;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
  @override
  int get statusCode => 200;
  @override
  int get contentLength => bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(bytes).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);
}

Future<void> _load() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<void> font(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(Future.value(ByteData.sublistView(File('$fonts/$file').readAsBytesSync())));
    }
    await loader.load();
  }

  await font('Roboto', ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']);
  await font('MaterialIcons', ['MaterialIcons-Regular.otf']);
  _tile = await _draw(256, 256, (canvas) {
    canvas.drawColor(const Color(0xFFEDF1EA), BlendMode.src);
    canvas.drawRect(const Rect.fromLTWH(150, 40, 70, 60), Paint()..color = const Color(0xFFCFE5C6));
    final street = Paint()
      ..color = Colors.white
      ..strokeWidth = 8;
    for (final at in [28.0, 128.0, 228.0]) {
      canvas.drawLine(Offset(at, 0), Offset(at, 256), street);
      canvas.drawLine(Offset(0, at), Offset(256, at), street);
    }
  });
  for (final (sky, hill) in const [
    (Color(0xFFF6D7A7), Color(0xFF3F7D58)),
    (Color(0xFFBFD7EA), Color(0xFF2F6690)),
    (Color(0xFFF2C6B4), Color(0xFF9A4C3A)),
    (Color(0xFFD9E4C3), Color(0xFF6B8F3A)),
  ]) {
    _photos.add(
      await _draw(480, 240, (canvas) {
        canvas.drawColor(sky, BlendMode.src);
        canvas.drawCircle(const Offset(360, 70), 34, Paint()..color = Colors.white70);
        for (final (x, height, shade) in const [(120.0, 130.0, .6), (330.0, 105.0, .8), (230.0, 70.0, 1.0)]) {
          canvas.drawPath(
            Path()
              ..moveTo(x - 260, 240)
              ..quadraticBezierTo(x, 240 - height * 2, x + 260, 240),
            Paint()..color = hill.withValues(alpha: shade),
          );
        }
      }),
    );
  }
}

void main() {
  final examples = jsonDecode(File(Platform.environment['EXAMPLES']!).readAsStringSync()) as Map;
  final only = Platform.environment['ONLY']?.split(',');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _load();
    HttpOverrides.global = _Web();
  });

  for (final MapEntry(key: name as String, value: example as Map) in examples.entries) {
    if (only != null && !only.contains(name)) continue;
    testWidgets(name, (tester) async {
      final width = (example['width'] as num? ?? 360).toDouble(), isPage = example['isPage'] == true;
      final wanted = (example['height'] as num?)?.toDouble();
      final frame = GlobalKey();
      // Tests draw a black line in place of a shadow.
      debugDisableShadows = false;
      void size(double height) => tester.view
        ..devicePixelRatio = 2
        ..physicalSize = Size(width, height) * 2;
      size(wanted ?? (isPage ? 330 : 120));
      addTearDown(tester.view.reset);

      final params = {...?example['params'] as Map?}.cast<String, dynamic>();
      await tester.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: Pixavel(
            client: PixavelClient(ExampleHost(example)),
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(colorSchemeSeed: const Color(0xFF0F766E), fontFamily: 'Roboto'),
              home: isPage
                  ? PixavelPage('example', params: params)
                  : Scaffold(
                      // A list fills the height it is given, and anything else is as high as it is.
                      body: wanted == null
                          ? SingleChildScrollView(child: PixavelView('example', params: params))
                          : PixavelView('example', params: params),
                    ),
            ),
          ),
        ),
      );
      Future<void> settle() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
          await tester.pump(const Duration(milliseconds: 300));
        }
      }

      await settle();
      if (example['tap'] case final String label) {
        await tester.tap(find.text(label).first);
        await settle();
      }
      if (wanted == null) {
        // As high as what is on it.
        final height = tester.view.physicalSize.height / 2;
        final more = tester
            .stateList<ScrollableState>(find.byType(Scrollable))
            .where((one) => one.axisDirection == AxisDirection.down && one.position.hasContentDimensions)
            .map((one) => one.position.maxScrollExtent)
            .fold(0.0, max);
        size((height + more).ceilToDouble());
        await settle();
      }
      if (name == 'addon-signature') {
        final pad = tester.getRect(
          find.descendant(of: find.byType(AlertDialog), matching: find.byType(ClipRect)).first,
        );
        for (final line in const [
          [(.15, .6), (.22, .25), (.3, .3), (.25, .6), (.38, .55), (.42, .4), (.47, .6)],
          [(.5, .6), (.56, .4), (.62, .6), (.68, .4), (.74, .6), (.88, .45)],
        ]) {
          Offset at((double, double) p) => pad.topLeft + Offset(p.$1 * pad.width, p.$2 * pad.height);
          final finger = await tester.startGesture(at(line.first));
          for (final p in line) {
            await finger.moveTo(at(p));
          }
          await finger.up();
        }
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image = await (frame.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('${Platform.environment['OUT']}/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      debugDisableShadows = true;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
    });
  }
}

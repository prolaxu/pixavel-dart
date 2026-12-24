import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';
import 'package:pixavel_maps/pixavel_maps.dart';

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

class NoTiles extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => MemoryImage(
    base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=='),
  );
}

void main() {
  final maps = PixavelMaps(appId: 'test', tileProvider: NoTiles.new);

  test('only what is on this planet is a place', () {
    expect(readPlace({'lat': '27.7', 'lng': 85})?.latitude, 27.7);
    expect(readPlace([27.7, 85.3])?.longitude, 85.3);
    for (final wrong in [
      null,
      'x',
      {'lat': 1},
      {'lat': 91, 'lng': 0},
      {'lat': 0, 'lng': 181},
      {'lat': double.nan, 'lng': 0},
      [1],
    ]) {
      expect(readPlace(wrong), isNull, reason: '$wrong');
    }
  });

  testWidgets('each place is on the map, and says which one it is', (tester) async {
    await show(
      tester,
      {
        'type': 'map',
        'props': {
          'items': {r'$': 'state.shops'},
          'name': 'name',
          'height': 400,
        },
        'on': {
          'tap': [
            {
              'do': 'set',
              'path': 'state.out',
              'value': {
                r'$t': [
                  'got ',
                  {r'$': 'event.id'},
                ],
              },
            },
          ],
        },
      },
      maps,
      state: {
        'shops': [
          {'id': 1, 'name': 'Thamel', 'lat': 27.71, 'lng': 85.31},
          {'id': 2, 'name': 'Patan', 'lat': 27.67, 'lng': 85.32},
          {'id': 3, 'name': 'Nowhere', 'lat': null, 'lng': null},
        ],
      },
    );
    expect(find.byIcon(Icons.location_on), findsNWidgets(2));
    await tester.tap(find.byTooltip('Patan'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('got 2'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('no places at all is a map of the world', (tester) async {
    await show(tester, {
      'type': 'map',
      'props': {
        'items': {r'$': 'state.none'},
      },
    }, maps);
    expect(tester.takeException(), isNull);
    expect(find.byType(FlutterMap), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a tap chooses a place', (tester) async {
    await show(
      tester,
      {
        'type': 'place',
        'model': 'state.place',
        'props': {
          'near': [27.7, 85.3],
          'label': 'Shop',
        },
        'on': {
          'change': [
            {
              'do': 'set',
              'path': 'state.out',
              'value': {
                r'$t': [
                  'at ',
                  {r'$': 'state.place.lat'},
                ],
              },
            },
          ],
        },
      },
      maps,
      state: {'place': null},
    );
    expect(find.byIcon(Icons.location_on), findsNothing);
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byIcon(Icons.location_on), findsOneWidget);
    expect(find.textContaining('at 27.7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/pixavel.dart';

typedef Api = FutureOr<UiResponse> Function(String method, String path, Map<String, dynamic>? query, Object? body);

/// A server and an app in one: serves [pages], and gives every other request to [api].
class TestHost extends PixavelHost {
  TestHost(this.pages, {this.api, this.manifest = const {}, this.onNative});

  final Map<String, Map> pages;
  final Api? api;
  Map<String, Object?> manifest;
  final Object? Function(String name, Map args)? onNative;

  /// What a page's hash is now; change it to publish a new version.
  String hash = 'v1';
  bool offline = false;

  final List<String> calls = [];
  final List<String> toasts = [];

  /// How often each `probe` piece was built, by its id.
  final Map<String, int> built = {};

  Iterable<String> get apiCalls => calls.where((call) => !call.contains('api/pixavel/'));

  @override
  Map<String, UiBuilder> get components => {
    'probe': (b) {
      final id = b.text('id');
      built[id] = (built[id] ?? 0) + 1;
      return Text(b.text('text'));
    },
  };

  @override
  Future<UiResponse> request(String method, String path, {Map<String, dynamic>? query, Object? body}) async {
    calls.add('$method $path');
    if (offline) return const UiResponse(0);
    if (path == 'api/pixavel/manifest') {
      return UiResponse(200, {
        'schema': 1,
        'pages': {for (final name in pages.keys) name: hash},
        ...manifest,
      });
    }
    if (path.startsWith('api/pixavel/pages/')) {
      final page = pages[path.split('/').last];
      return page == null ? const UiResponse(404) : UiResponse(200, page);
    }
    return api!(method, path, query, body);
  }

  @override
  void toast(BuildContext context, String message, String? tone) => toasts.add(message);

  @override
  Future<Object?> native(BuildContext context, String name, Map<String, dynamic> args) async =>
      onNative?.call(name, args);
}

Map<String, Object?> path(String path) => {r'$': path};

Map<String, Object?> op(String name, List<Object?> args) => {r'$op': name, 'args': args};

Map<String, Object?> node(
  String type, {
  Map<String, Object?> props = const {},
  List<Map> children = const [],
  Object? model,
  Map<String, List<Map>> on = const {},
  Map<String, List<Map>> slots = const {},
  Object? condition,
}) => {'type': type, 'props': props, 'children': children, 'model': ?model, 'on': on, 'slots': slots, 'if': ?condition};

Map<String, Object?> text(Object? value) => node('text', props: {'text': value});

Map<String, Object?> column(List<Map> children) => node('column', children: children);

Map<String, Object?> button(String label, List<Map> tap) => node('button', props: {'label': label}, on: {'tap': tap});

/// Through JSON and back, as a real page is.
Map page(Map body, {Map state = const {}, List<Map> onLoad = const [], Object title = 'Page', Map? footer}) =>
    jsonDecode(
          jsonEncode({'schema': 1, 'title': title, 'state': state, 'onLoad': onLoad, 'body': body, 'footer': ?footer}),
        )
        as Map;

Object? spec(String file) => jsonDecode(File('test/spec/$file').readAsStringSync());

Map sample(String name) => spec('samples/$name.json') as Map;

Widget inApp(PixavelClient client, Widget child) => Pixavel(
  client: client,
  child: MaterialApp(home: child),
);

/// Opens page `p` of [host], or the one called [name].
Future<PixavelClient> open(
  WidgetTester tester,
  TestHost host, {
  String name = 'p',
  Map<String, dynamic> params = const {},
  PixavelClient? client,
}) async {
  client ??= PixavelClient(host);
  await tester.pumpWidget(inApp(client, PixavelPage(name, params: params)));
  await tester.pumpAndSettle();
  return client;
}

Future<void> tap(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pump();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pixavel/src/app/plugin.dart';
import 'package:pixavel/src/core/expr.dart';
import 'package:pixavel/src/core/scope.dart';
import 'package:pixavel/pixavel.dart';

import 'helpers.dart';

/// The rules every renderer shares: spec/values.json.
void main() {
  final file = spec('values.json') as Map;
  final locals = (file['scope'] as Map).cast<String, Object?>();
  final scope = UiScope(
    UiPageController(
      host: TestHost({}),
      registry: UiRegistry(TestHost({})),
      state: UiState(locals['state']),
      shared: UiState(),
      owner: _NoState(),
    ),
    locals,
  );

  for (final (i, example as Map) in (file['cases'] as List).indexed) {
    test('case ${i + 1}: ${example['value']}', () {
      final value = Expr.compile(example['value']).eval(scope);
      if (example.containsKey('gives')) expect(value, example['gives']);
      if (example.containsKey('text')) expect(asText(value), example['text']);
    });
  }

  test('a value in an address cannot add a part or a query', () {
    final url = Expr.compile({
      r'$t': ['api/offers/', path('params.id'), '/lines'],
    });
    expect(
      asUrl(
        url,
        scope.child({
          'params': {'id': '../users?a=1'},
        }),
      ),
      'api/offers/..%2Fusers%3Fa%3D1/lines',
    );
  });

  test('dots cannot climb to another address', () {
    final url = Expr.compile({
      r'$t': ['api/offers/', path('params.id')],
    });
    expect(
      asUrl(
        url,
        scope.child({
          'params': {'id': '..'},
        }),
      ),
      'api/offers/',
    );
  });

  test('a path on its own as an address is escaped too', () {
    expect(
      asUrl(
        Expr.compile(path('params.id')),
        scope.child({
          'params': {'id': 'a/b?c'},
        }),
      ),
      'a%2Fb%3Fc',
    );
  });
}

class _NoState extends State<StatefulWidget> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

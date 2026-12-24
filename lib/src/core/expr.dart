import '../app/host.dart';
import '../app/plugin.dart';
import 'json.dart';
import 'scope.dart';
import 'state.dart';

/// A value of a page, compiled once when the page is loaded.
///
/// Drawing evaluates these over and over, so all parsing happens in [compile], and
/// [watches] says beforehand which state the value depends on. What each expression gives
/// is written down in spec/values.json, which the tests run.
sealed class Expr {
  const Expr();

  Object? eval(UiScope scope);

  /// The `state.…` and `shared.…` paths this reads.
  Iterable<String> get watches => const [];

  static Expr compile(Object? json) {
    if (json is List) {
      final items = [for (final item in json) compile(item)];
      return items.every((e) => e is Literal) ? Literal(json) : _ListOf(items);
    }
    if (json is! Map) return Literal(json);

    if (json[r'$'] case final String path) return _Path(path);
    if (json[r'$t'] case final List parts) return _Text([for (final part in parts) compile(part)]);
    if (json[r'$op'] case final String op) {
      return _Op(op, [for (final arg in asList(json['args'])) compile(arg)]);
    }

    final entries = {for (final e in json.entries) '${e.key}': compile(e.value)};
    return entries.values.every((e) => e is Literal) ? Literal(json) : _MapOf(entries);
  }
}

class Literal extends Expr {
  const Literal(this.value);
  final Object? value;

  @override
  Object? eval(UiScope scope) => value;
}

class _Path extends Expr {
  _Path(this._path) : _keys = _path.split('.');
  final String _path;
  final List<String> _keys;

  @override
  Object? eval(UiScope scope) => scope.read(_keys);

  @override
  Iterable<String> get watches => _keys.first == 'state' || _keys.first == 'shared' ? [_path] : const [];
}

/// Text with values in it.
class _Text extends Expr {
  const _Text(this.parts);
  final List<Expr> parts;

  @override
  Object? eval(UiScope scope) => [for (final part in parts) asText(part.eval(scope))].join();

  @override
  Iterable<String> get watches => parts.expand((part) => part.watches);
}

class _ListOf extends Expr {
  const _ListOf(this.items);
  final List<Expr> items;

  @override
  Object? eval(UiScope scope) => [for (final item in items) item.eval(scope)];

  @override
  Iterable<String> get watches => items.expand((item) => item.watches);
}

class _MapOf extends Expr {
  const _MapOf(this.entries);
  final Map<String, Expr> entries;

  @override
  Object? eval(UiScope scope) => <String, dynamic>{for (final e in entries.entries) e.key: e.value.eval(scope)};

  @override
  Iterable<String> get watches => entries.values.expand((value) => value.watches);
}

/// An operation. These three decide for themselves which arguments are worked out; every
/// other is a plain function, from the package or the app.
class _Op extends Expr {
  const _Op(this.name, this.args);
  final String name;
  final List<Expr> args;

  @override
  Iterable<String> get watches => args.expand((arg) => arg.watches);

  @override
  Object? eval(UiScope scope) {
    Object? arg(int i) => i < args.length ? args[i].eval(scope) : null;
    final registry = scope.page.registry;

    switch (name) {
      case 'if':
        return truthy(arg(0)) ? arg(1) : arg(2);
      case 'match':
        final key = asText(arg(0)), cases = arg(1);
        return cases is Map && cases.containsKey(key) ? cases[key] : arg(2);
      case 'format':
        final kind = asText(arg(1)), format = registry.formats[kind];
        return format != null ? format(arg(0)) : scope.page.host.format(kind, arg(0));
    }
    // One from a newer server is blank. Better in one place than no page.
    try {
      return registry.operations[name]?.call([for (final arg in args) arg.eval(scope)]);
    } catch (error, stack) {
      reportError(error, stack);
      return null;
    }
  }
}

final Map<String, UiOperation> builtInOperations = {
  'eq': (args) => _same(args[0], args[1]),
  'ne': (args) => !_same(args[0], args[1]),
  'gt': (args) => _compare(args[0], args[1]) > 0,
  'lt': (args) => _compare(args[0], args[1]) < 0,
  'and': (args) => args.every(truthy),
  'or': (args) => args.any(truthy),
  'not': (args) => !truthy(args[0]),
  'or_else': (args) => truthy(args[0]) ? args[0] : args[1],
  'in': (args) => args[1] is List && (args[1] as List).any((item) => _same(item, args[0])),
  'add': (args) => _reckon(args, (a, b) => a + b),
  'sub': (args) => _reckon(args, (a, b) => a - b),
  'mul': (args) => _reckon(args, (a, b) => a * b),
  // Nothing divided is nothing, and not an error on somebody's phone.
  'div': (args) => _reckon(args, (a, b) => b == 0 ? 0 : a / b),
  'round': (args) {
    final digits = (asNumber(args.elementAtOrNull(1)) ?? 0).toInt().clamp(0, 10);
    return tidy(num.parse((asNumber(args[0]) ?? 0).toStringAsFixed(digits)));
  },
  'sum': _sum,
  'count': (args) => switch (args[0]) {
    final List list => list.length,
    final Map map => map.length,
    _ => 0,
  },
};

num _reckon(List<Object?> args, num Function(num a, num b) step) =>
    tidy(args.map((arg) => asNumber(arg) ?? 0).reduce(step));

/// Over the entries of a list: each one's fields multiplied, or the entry itself. A path
/// such as `product.price` is a field too.
num _sum(List<Object?> args) {
  final fields = args.skip(1);
  num total = 0;
  for (final entry in asList(args.first)) {
    total += fields.isEmpty
        ? asNumber(entry) ?? 0
        : fields.fold<num>(1, (product, field) => product * (asNumber(readPath(entry, asText(field).split('.'))) ?? 0));
  }
  return tidy(total);
}

/// Computers count 0.1 + 0.2 as 0.30000000000000004; people do not.
num tidy(num value) {
  if (value is int || !value.isFinite) return value;
  final short = num.parse(value.toStringAsFixed(10));
  return short == short.truncateToDouble() && short.abs() < 9e15 ? short.toInt() : short;
}

/// An API sends an id as 5 in one place and as "5" in the next.
bool _same(Object? a, Object? b) {
  if (a == b) return true;
  if (a == null || b == null) return false;
  if (a is bool || b is bool) return truthy(a) == truthy(b);
  if (a is num || b is num) return asNumber(a) != null && asNumber(a) == asNumber(b);
  return false;
}

int _compare(Object? a, Object? b) {
  final x = asNumber(a ?? 0), y = asNumber(b ?? 0);
  return x != null && y != null ? x.compareTo(y) : asText(a).compareTo(asText(b));
}

/// 5 and "5", or null when it is no number.
num? asNumber(Object? value) => value is num ? value : num.tryParse(asText(value));

/// Empty is null, false, 0, "0", "" and a list or object with nothing in it.
bool truthy(Object? value) => switch (value) {
  null || false || '' || '0' => false,
  final num number => number != 0,
  final List list => list.isNotEmpty,
  final Map map => map.isNotEmpty,
  _ => true,
};

/// How a value reads inside text. The same on every platform: Dart itself would write
/// 5.0 and true, where the server that sent them writes 5 and 1.
String asText(Object? value) => switch (value) {
  null || List() || Map() => '',
  final bool on => on ? '1' : '0',
  final double number when number.isFinite && number == number.truncateToDouble() => number.toStringAsFixed(0),
  _ => '$value',
};

/// The path of a request. Every value put into it is escaped, so it cannot add a part or
/// a query of its own.
String asUrl(Expr url, UiScope scope) => switch (url) {
  Literal(:final value) => asText(value),
  _Text(:final parts) => [for (final part in parts) asUrl(part, scope)].join(),
  _ => _urlPart(asText(url.eval(scope))),
};

/// Dots alone would climb to the path above, and escaping does not change them.
String _urlPart(String value) => value == '.' || value == '..' ? '' : Uri.encodeComponent(value);

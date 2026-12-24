import 'package:flutter/widgets.dart';

import '../app/host.dart';
import '../app/plugin.dart';
import '../core/expr.dart';
import '../core/json.dart';

/// The rules this package knows, besides `required`, `accepted`, `min` and `max`, which
/// [checkRules] sees to. What is said about them is [PixavelHost.mistake].
final Map<String, UiRule> builtInRules = {
  'number': (value, _) => num.tryParse(value) == null ? '' : null,
  'integer': (value, _) => int.tryParse(value) == null ? '' : null,
  'digits': (value, param) => RegExp('^[0-9]{${int.tryParse(param ?? '') ?? '1,'}}\$').hasMatch(value) ? null : '',
  'email': (value, _) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value) ? null : '',
  'url': (value, _) => switch (Uri.tryParse(value)) {
    Uri(scheme: 'http' || 'https', :final host) when host.contains('.') => null,
    _ => '',
  },
  'same': (value, param) => value == param?.trim() ? null : '',
  'after': (value, param) => _isPast(value, param, 1) ? '' : null,
  'before': (value, param) => _isPast(value, param, -1) ? '' : null,
};

/// Whether [value] is not on the [side] of [limit] where it should be. Days, times and
/// moments as this package keeps them sort as text.
bool _isPast(String value, String? limit, int side) =>
    limit != null && limit.isNotEmpty && value.compareTo(limit).sign != side;

/// What is wrong with [value], or null. Laravel's names and meaning: `min:3` is a length,
/// or an amount next to `number`. An empty value is only wrong when it is required, and
/// a rule nobody knows is left to the server.
///
/// [messages] are the page's own words, by the name of the rule.
String? checkRules(UiRegistry registry, PixavelHost host, Object? rules, Object? value, {Object? messages}) {
  final given = [
    for (final rule in asList(rules))
      if (asText(rule) case final text when text.isNotEmpty) _split(text),
  ];
  if (given.isEmpty) return null;
  final names = {for (final (name, _) in given) name};
  final isAmount = names.contains('number') || names.contains('integer');

  String say(String name, String? param, String said) =>
      asText(asMap(messages)[name]).nullIfEmpty ??
      said.nullIfEmpty ??
      host.mistake(name, param, isAmount: isAmount, isList: value is List);

  if (names.contains('accepted') && !truthy(value)) return say('accepted', null, '');
  final text = switch (value) {
    final List list => list.isEmpty ? '' : '[]',
    // A record that was looked up.
    final Map map => map.isEmpty ? '' : '{}',
    _ => asText(value).trim(),
  };
  if (text.isEmpty) return names.contains('required') ? say('required', null, '') : null;

  final size = value is List
      ? value.length
      : isAmount
      ? num.tryParse(text) ?? 0
      : text.characters.length;
  for (final (name, param) in given) {
    final limit = num.tryParse(param ?? '');
    final wrong = switch (registry.rules[name]) {
      final check? => check(text, param),
      _ when name == 'min' => limit != null && size < limit ? '' : null,
      _ when name == 'max' => limit != null && size > limit ? '' : null,
      _ => null,
    };
    if (wrong != null) return say(name, param, wrong);
  }
  return null;
}

(String, String?) _split(String rule) {
  final colon = rule.indexOf(':');
  return colon < 0 ? (rule, null) : (rule.substring(0, colon), rule.substring(colon + 1));
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

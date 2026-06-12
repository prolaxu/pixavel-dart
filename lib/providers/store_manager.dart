import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Generic reactive store container driven entirely by JSON config.
class StoreManager extends ChangeNotifier {
  final Map<String, Store> _stores = {};
  final Map<String, Map<String, dynamic>> _initialStates = {};
  final Map<String, Map<String, dynamic>> _computedRules = {};
  final Set<String> _persistableStores = {};

  void initializeStores(Map<String, dynamic> storesConfig) {
    storesConfig.forEach((storeName, config) {
      final state = _cloneMap(config['state'] ?? {});
      _stores[storeName] = Store(storeName, state);
      _initialStates[storeName] = _cloneMap(state);
      if (config['computed'] is Map) {
        _computedRules[storeName] =
            Map<String, dynamic>.from(config['computed'] as Map);
      }
      if (config['persist'] == true) {
        _persistableStores.add(storeName);
      }
    });
  }

  Store? getStore(String name) => _stores[name];

  Map<String, dynamic>? initialStateFor(String storeName) =>
      _initialStates[storeName];

  Map<String, dynamic>? computedRulesFor(String storeName) =>
      _computedRules[storeName];

  void setValue(String storeName, String field, dynamic value) {
    final store = _stores[storeName];
    if (store == null) return;
    store.setState(field, value);
    _applyComputedFields(storeName);
    notifyListeners();
    if (_persistableStores.contains(storeName)) {
      _persistStore(storeName);
    }
  }

  void resetStore(String storeName) {
    final initial = _initialStates[storeName];
    final store = _stores[storeName];
    if (initial == null || store == null) return;
    store.state
      ..clear()
      ..addAll(_cloneMap(initial));
    notifyListeners();
    if (_persistableStores.contains(storeName)) {
      _persistStore(storeName);
    }
  }

  void increment(String storeName, String field, {int amount = 1}) {
    final store = _stores[storeName];
    if (store == null) return;
    final current = store.state[field];
    if (current is int) {
      store.state[field] = current + amount;
    } else if (current is double) {
      store.state[field] = current + amount;
    } else if (current is num) {
      store.state[field] = current + amount;
    }
    _applyComputedFields(storeName);
    notifyListeners();
    if (_persistableStores.contains(storeName)) {
      _persistStore(storeName);
    }
  }

  void decrement(String storeName, String field, {int amount = 1}) {
    increment(storeName, field, amount: -amount);
  }

  List<dynamic> listValue(String storeName, String field) {
    final value = _stores[storeName]?.state[field];
    if (value is List) return List.from(value);
    return [];
  }

  void setList(String storeName, String field, List<dynamic> value) {
    final store = _stores[storeName];
    if (store == null) return;
    store.setState(field, value);
    _applyComputedFields(storeName);
    notifyListeners();
    if (_persistableStores.contains(storeName)) {
      _persistStore(storeName);
    }
  }

  void applyComputedFields(String storeName) {
    _applyComputedFields(storeName);
    notifyListeners();
  }

  Future<void> _persistStore(String storeName) async {
    final store = _stores[storeName];
    if (store == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'flutter_php_$storeName',
        jsonEncode(store.state),
      );
    } catch (_) {
      // Silently ignore (e.g. in test environments).
    }
  }

  Future<void> restorePersistedStores() async {
    for (final storeName in _persistableStores) {
      final store = _stores[storeName];
      if (store == null) continue;
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString('flutter_php_$storeName');
        if (saved == null || saved.isEmpty) continue;
        final data = jsonDecode(saved) as Map<String, dynamic>;
        store.state.clear();
        store.state.addAll(data);
        _applyComputedFields(storeName);
      } catch (_) {}
    }
    if (_persistableStores.isNotEmpty) {
      notifyListeners();
    }
  }

  void _applyComputedFields(String storeName) {
    final rules = _computedRules[storeName];
    final store = _stores[storeName];
    if (rules == null || store == null) return;

    for (var pass = 0; pass < 3; pass++) {
      rules.forEach((field, rule) {
        if (rule is! Map) return;
        final computed =
            _computeField(store.state, Map<String, dynamic>.from(rule));
        if (computed != null) {
          store.state[field] = computed;
        }
      });
    }
  }

  static double? _parseNumber(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) {
      final cleaned = value.replaceAll(RegExp(r'[^\d.-]'), '');
      return double.tryParse(cleaned);
    }
    return null;
  }

  static String _formatAmount(double amount, String prefix, int decimals) {
    return '$prefix${amount.toStringAsFixed(decimals)}';
  }

  dynamic _computeField(Map<String, dynamic> state, Map<String, dynamic> rule) {
    final op = rule['op'] as String?;
    if (op == null) return null;

    switch (op) {
      case 'listSum':
      case 'listProductSumAmount':
      case 'listProductSum':
        final path = rule['path'] as String?;
        if (path == null) return null;
        final list = _readPath(state, path);
        if (list is! List) return null;

        if (op == 'listSum') {
          final field = rule['field'] as String? ?? 'quantity';
          num sum = 0;
          for (final item in list) {
            if (item is Map) {
              final value = _parseNumber(item[field]);
              if (value != null) sum += value;
            }
          }
          return sum;
        }

        final amount = _sumListProducts(
          list,
          rule['priceField'] as String? ?? 'price',
          rule['quantityField'] as String? ?? 'quantity',
        );
        if (op == 'listProductSumAmount') {
          return amount;
        }
        return _formatAmount(
          amount,
          rule['prefix'] as String? ?? '',
          rule['decimals'] as int? ?? 2,
        );
      case 'formatAmount':
        final source = _readPath(state, rule['sourceField'] as String? ?? '');
        final amount = _parseNumber(source);
        if (amount == null) return null;
        return _formatAmount(
          amount,
          rule['prefix'] as String? ?? '',
          rule['decimals'] as int? ?? 2,
        );
      case 'percentageOfField':
        final source = _readPath(state, rule['sourceField'] as String? ?? '');
        final amount = _parseNumber(source);
        if (amount == null) return null;
        final percent = _parseNumber(rule['percent']) ?? 0;
        final result = amount * (percent / 100);
        final prefix = rule['prefix'] as String?;
        if (prefix != null) {
          return _formatAmount(
            result,
            prefix,
            rule['decimals'] as int? ?? 2,
          );
        }
        return double.parse(result.toStringAsFixed(2));
      case 'constantFormatted':
        final value = _parseNumber(rule['value']) ?? 0;
        return _formatAmount(
          value,
          rule['prefix'] as String? ?? '',
          rule['decimals'] as int? ?? 2,
        );
      case 'sumAmountFields':
        var sum = 0.0;
        for (final field in rule['fields'] as List? ?? const []) {
          final value = _parseNumber(_readPath(state, field.toString()));
          if (value != null) sum += value;
        }
        sum += _parseNumber(rule['add']) ?? 0;
        final prefix = rule['prefix'] as String?;
        if (prefix != null) {
          return _formatAmount(
            sum,
            prefix,
            rule['decimals'] as int? ?? 2,
          );
        }
        return double.parse(sum.toStringAsFixed(2));
      default:
        return null;
    }
  }

  double _sumListProducts(
    List list,
    String priceField,
    String quantityField,
  ) {
    var total = 0.0;
    for (final item in list) {
      if (item is! Map) continue;
      final price = _parseNumber(item[priceField]);
      final qty = _parseNumber(item[quantityField]) ?? 1;
      if (price != null) {
        total += price * qty;
      }
    }
    return double.parse(total.toStringAsFixed(2));
  }

  dynamic readPath(String storeName, String path) {
    final store = _stores[storeName];
    if (store == null) return null;
    return _readPath(store.state, path);
  }

  dynamic _readPath(dynamic source, String path) {
    dynamic current = source;
    for (final part in path.split('.')) {
      if (current is Map) {
        current = current[part];
      } else {
        return null;
      }
    }
    return current;
  }

  String evaluateExpression(String expression) {
    final regex = RegExp(r'\{\{([^}]+)\}\}');
    return expression.replaceAllMapped(regex, (match) {
      final path = match.group(1)!;
      final parts = path.split('.');
      if (parts.first == 'store' && parts.length >= 3) {
        final storeName = parts[1];
        final field = parts.sublist(2).join('.');
        final value = readPath(storeName, field);
        return value?.toString() ?? '';
      }
      return '';
    });
  }

  Map<String, dynamic> _cloneMap(Map<String, dynamic> source) {
    return source.map(
      (key, value) => MapEntry(
        key,
        value is Map ? _cloneMap(Map<String, dynamic>.from(value)) : value,
      ),
    );
  }
}

class Store {
  final String name;
  final Map<String, dynamic> state;

  Store(this.name, Map<String, dynamic> initialState)
      : state = Map<String, dynamic>.from(initialState);

  void setState(String key, dynamic value) {
    state[key] = value;
  }
}

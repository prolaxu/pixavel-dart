import '../providers/store_manager.dart';

class ExpressionResolver {
  static dynamic resolveValue(
    dynamic value, {
    required StoreManager storeManager,
    Map<String, String> parameters = const {},
    Map<String, dynamic>? itemData,
  }) {
    if (value is String) {
      final fullMatch = RegExp(r'^\{\{([^}]+)\}\}$').firstMatch(value.trim());
      if (fullMatch != null) {
        final native = _resolveNativeBinding(
          fullMatch.group(1)!,
          storeManager: storeManager,
          parameters: parameters,
          itemData: itemData,
        );
        if (native != null) return native;
      }

      var resolved = _resolveStoreBindings(value, storeManager);
      for (final entry in parameters.entries) {
        resolved = resolved.replaceAll('{{params.${entry.key}}}', entry.value);
      }
      if (itemData != null) {
        resolved = _resolveItemBindings(resolved, itemData);
      }
      return resolved;
    }
    if (value is Map) {
      return resolveMap(
        Map<String, dynamic>.from(value),
        storeManager: storeManager,
        parameters: parameters,
        itemData: itemData,
      );
    }
    return value;
  }

  static Map<String, dynamic> resolveMap(
    Map<String, dynamic> input, {
    required StoreManager storeManager,
    Map<String, String> parameters = const {},
    Map<String, dynamic>? itemData,
  }) {
    return input.map(
      (key, value) => MapEntry(
        key,
        resolveValue(
          value,
          storeManager: storeManager,
          parameters: parameters,
          itemData: itemData,
        ),
      ),
    );
  }

  static dynamic _resolveNativeBinding(
    String path, {
    required StoreManager storeManager,
    Map<String, String> parameters = const {},
    Map<String, dynamic>? itemData,
  }) {
    if (path.startsWith('store.')) {
      final parts = path.split('.');
      if (parts.length >= 3) {
        return storeManager.readPath(parts[1], parts.sublist(2).join('.'));
      }
      return null;
    }

    if (path.startsWith('params.')) {
      return parameters[path.substring(7)];
    }

    if (path.startsWith('item.') && itemData != null) {
      dynamic current = itemData;
      for (final part in path.substring(5).split('.')) {
        if (current is Map) {
          current = current[part];
        } else {
          return null;
        }
      }
      return current;
    }

    return null;
  }

  static String _resolveStoreBindings(String text, StoreManager storeManager) {
    if (!text.contains('{{')) return text;
    final regex = RegExp(r'\{\{([^}]+)\}\}');
    return text.replaceAllMapped(regex, (match) {
      final expression = match.group(1)!;
      if (expression.startsWith('item.') || expression.startsWith('params.')) {
        return match.group(0)!;
      }
      return storeManager.evaluateExpression('{{$expression}}');
    });
  }

  static String _resolveItemBindings(String text, Map<String, dynamic> itemData) {
    final regex = RegExp(r'\{\{([^}]+)\}\}');
    return text.replaceAllMapped(regex, (match) {
      final path = match.group(1)!;
      if (!path.startsWith('item.')) return match.group(0)!;
      dynamic current = itemData;
      for (final part in path.substring(5).split('.')) {
        if (current is Map) {
          current = current[part];
        } else {
          return '';
        }
      }
      return current?.toString() ?? '';
    });
  }
}

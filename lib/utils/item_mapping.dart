class ItemMapping {
  static Map<String, String> mapItem(
    dynamic item,
    Map<String, dynamic> mapping,
  ) {
    final result = <String, String>{};
    mapping.forEach((key, value) {
      if (value is String) {
        result[key] = resolveValue(item, value);
      }
    });
    return result;
  }

  static String resolveValue(dynamic item, String template) {
    if (!template.contains('{{')) {
      return readPath(item, template);
    }

    final regex = RegExp(r'\{\{([^}]+)\}\}');
    return template.replaceAllMapped(regex, (match) {
      var expression = match.group(1)!;
      if (expression.startsWith('item.')) {
        return readPath(item, expression.substring(5));
      }
      return readPath(item, expression);
    });
  }

  static String readPath(dynamic item, String path) {
    dynamic current = item;
    for (var part in path.split('.')) {
      if (current is Map) {
        current = current[part];
      } else {
        return '';
      }
    }
    return current?.toString() ?? '';
  }
}

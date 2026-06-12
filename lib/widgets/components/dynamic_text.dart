import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/item_data_scope.dart';
import '../../providers/store_manager.dart';

class DynamicText extends StatelessWidget {
  final String template;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;

  const DynamicText({
    super.key,
    required this.template,
    this.style,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<StoreManager>(
      builder: (context, storeManager, child) {
        final item = ItemDataScope.maybeOf(context);
        final resolvedText = _resolveTemplate(template, storeManager, item);
        return Text(
          resolvedText,
          style: style,
          maxLines: maxLines,
          overflow: overflow,
        );
      },
    );
  }

  String _resolveTemplate(
    String template,
    StoreManager storeManager,
    Map<String, dynamic>? item,
  ) {
    final regex = RegExp(r'\{\{([^}]+)\}\}');
    return template.replaceAllMapped(regex, (match) {
      final expression = match.group(1)!;
      if (expression.startsWith('item.') && item != null) {
        return _readPath(item, expression.substring(5))?.toString() ?? '';
      }
      return storeManager.evaluateExpression('{{$expression}}');
    });
  }

  dynamic _readPath(Map<String, dynamic> source, String path) {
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
}

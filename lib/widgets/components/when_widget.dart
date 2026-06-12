import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../providers/item_data_scope.dart';
import '../../providers/store_manager.dart';
import '../dynamic_widget_builder.dart';

class WhenWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const WhenWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return Consumer<StoreManager>(
      builder: (context, storeManager, child) {
        final watch = props['watch'] as String? ?? '';
        final expected = props['equals'];
        final item = ItemDataScope.maybeOf(context);
        final actual = _resolveWatch(watch, storeManager, item);
        final matches = _matches(actual, expected);

        if (matches) {
          return DynamicWidgetBuilder.build(
            children.first as Map<String, dynamic>,
            context,
            config,
            parameters,
            itemData: item,
          );
        }

        if (children.length > 1) {
          return DynamicWidgetBuilder.build(
            children[1] as Map<String, dynamic>,
            context,
            config,
            parameters,
            itemData: item,
          );
        }

        return const SizedBox.shrink();
      },
    );
  }

  dynamic _resolveWatch(
    String watch,
    StoreManager storeManager,
    Map<String, dynamic>? item,
  ) {
    final trimmed = watch.trim();
    if (trimmed.startsWith('{{') && trimmed.endsWith('}}')) {
      final path = trimmed.substring(2, trimmed.length - 2).trim();
      if (path.startsWith('store.')) {
        final parts = path.split('.');
        if (parts.length >= 3) {
          return storeManager.readPath(parts[1], parts.sublist(2).join('.'));
        }
      }
      if (path.startsWith('item.') && item != null) {
        return _readPath(item, path.substring(5));
      }
    }
    return storeManager.evaluateExpression(trimmed);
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

  bool _matches(dynamic actual, dynamic expected) {
    if (actual is bool && expected is bool) {
      return actual == expected;
    }
    if (actual is num && expected is num) {
      return actual == expected;
    }
    return actual?.toString() == expected?.toString();
  }
}

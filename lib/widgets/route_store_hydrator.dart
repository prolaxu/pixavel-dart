import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/store_manager.dart';

/// Applies route query parameters to known stores when a screen opens.
class RouteStoreHydrator extends StatefulWidget {
  final Map<String, String> parameters;
  final Widget child;

  const RouteStoreHydrator({
    super.key,
    required this.parameters,
    required this.child,
  });

  @override
  State<RouteStoreHydrator> createState() => _RouteStoreHydratorState();
}

class _RouteStoreHydratorState extends State<RouteStoreHydrator> {
  String? _hydratedKey;
  String? _scheduledKey;

  @override
  void initState() {
    super.initState();
    _scheduleHydration();
  }

  @override
  void didUpdateWidget(RouteStoreHydrator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parameters != widget.parameters) {
      _scheduleHydration();
    }
  }

  void _scheduleHydration() {
    final key = widget.parameters.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join('&');
    if (_hydratedKey == key || _scheduledKey == key) return;
    _scheduledKey = key;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scheduledKey = null;
      if (_hydratedKey == key) return;
      _hydratedKey = key;

      final storeManager = context.read<StoreManager>();
      _applyIfChanged(
        storeManager,
        'search',
        'category',
        widget.parameters['category'],
      );
      _applyIfChanged(
        storeManager,
        'search',
        'query',
        widget.parameters['q'] ?? widget.parameters['query'],
      );
    });
  }

  void _applyIfChanged(
    StoreManager storeManager,
    String storeName,
    String field,
    String? value,
  ) {
    if (value == null || value.isEmpty) return;
    final current = storeManager.readPath(storeName, field)?.toString();
    if (current == value) return;
    storeManager.setValue(storeName, field, value);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

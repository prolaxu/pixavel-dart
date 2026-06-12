import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/auth_session.dart';
import '../../config/app_config.dart';
import '../../utils/expression_resolver.dart';
import '../../utils/helpers.dart';
import '../../utils/item_mapping.dart';
import '../../providers/store_manager.dart';
import '../../providers/item_data_scope.dart';
import '../dynamic_widget_builder.dart';

class RemoteList extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const RemoteList({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    this.children = const [],
  });

  @override
  State<RemoteList> createState() => _RemoteListState();
}

class _RemoteListState extends State<RemoteList> {
  List<dynamic> _items = [];
  bool _loading = true;
  String? _error;
  StoreManager? _storeManager;
  Map<String, dynamic> _watchedValues = {};

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final storeManager = context.read<StoreManager>();
    if (_storeManager != storeManager) {
      _storeManager?.removeListener(_onStoreChanged);
      _storeManager = storeManager;
      _storeManager!.addListener(_onStoreChanged);
      _snapshotWatchedValues();
    }
  }

  @override
  void dispose() {
    _storeManager?.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _snapshotWatchedValues() {
    final keys = widget.props['watchStoreKeys'] as List<dynamic>?;
    if (keys == null || keys.isEmpty || _storeManager == null) {
      _watchedValues = {};
      return;
    }

    _watchedValues = {
      for (final key in keys)
        key.toString(): _storeManager!.evaluateExpression('{{store.$key}}'),
    };
  }

  void _onStoreChanged() {
    final keys = widget.props['watchStoreKeys'] as List<dynamic>?;
    if (keys == null || keys.isEmpty || _storeManager == null) return;

    for (final key in keys) {
      final keyStr = key.toString();
      final current = _storeManager!.evaluateExpression('{{store.$keyStr}}');
      if (_watchedValues[keyStr] != current) {
        _snapshotWatchedValues();
        _fetchData();
        return;
      }
    }
  }

  @override
  void didUpdateWidget(RemoteList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.props['dataSource'] != widget.props['dataSource']) {
      _fetchData();
    }
  }

  Future<void> _fetchData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      String dataSource = widget.props['dataSource'];
      dataSource = _resolveStoreValues(dataSource);

      final authSession = context.read<AuthSession>();
      final fullUrl = widget.config.environment.resolveApiUrl(dataSource);
      final response = await http.get(
        Uri.parse(fullUrl),
        headers: {
          'Content-Type': 'application/json',
          ...authSession.headers,
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final jsonData = _safeJsonDecode(response.body);
        final itemsPath = widget.props['itemsPath'] as String?;
        dynamic items = jsonData;
        if (itemsPath != null) {
          final pathParts = itemsPath.split('.');
          for (var part in pathParts) {
            items = items[part];
          }
        }
        setState(() {
          _items = List.from(items ?? []);
          _loading = false;
        });
      } else if (response.statusCode == 401) {
        if (mounted) {
          context.read<AuthSession>().clear();
          context.go(widget.config.environment.guestRedirectRoute);
        }
      } else {
        setState(() {
          _error = 'Failed to load data';
          _loading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _resolveStoreValues(String text) {
    final storeManager = context.read<StoreManager>();
    return ExpressionResolver.resolveValue(
      text,
      storeManager: storeManager,
      parameters: widget.parameters,
    ).toString();
  }

  dynamic _safeJsonDecode(String body) {
    if (body.isEmpty) return {};
    try {
      return jsonDecode(body);
    } catch (_) {
      return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _fetchData,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_items.isEmpty) {
      final emptyMessage =
          widget.props['emptyMessage'] as String? ?? 'No items found.';
      return Center(child: Text(emptyMessage));
    }

    final layout = widget.props['layout'] as String? ?? 'list';
    final itemMapping = widget.props['itemMapping'] as Map<String, dynamic>?;
    final itemType = widget.props['itemType'] as String? ?? 'DynamicCard';
    final crossAxisCount = JsonHelpers.asIntOr(widget.props['crossAxisCount'], 2);
    final childAspectRatio =
        JsonHelpers.asDoubleOr(widget.props['childAspectRatio'], 1.0);
    final onRemoveAction = widget.props['onRemoveAction'] as Map<String, dynamic>?;
    final hasCustomTemplate = widget.children.isNotEmpty;
    final itemTemplate = hasCustomTemplate ? widget.children.first as Map<String, dynamic> : null;

    Widget buildItem(dynamic item) {
      final itemData = item is Map<String, dynamic> ? item : <String, dynamic>{'value': item};

      if (hasCustomTemplate && itemTemplate != null) {
        return ItemDataScope(
          item: itemData,
          child: DynamicWidgetBuilder.build(
            itemTemplate,
            context,
            widget.config,
            widget.parameters,
            itemData: itemData,
          ),
        );
      }

      final mappedItem = ItemMapping.mapItem(item, itemMapping!);
      return DynamicWidgetBuilder.build(
        {
          'type': itemType,
          'props': _buildItemProps(mappedItem, onRemoveAction),
        },
        context,
        widget.config,
        widget.parameters,
        itemData: itemData,
      );
    }

    if (layout == 'grid') {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: childAspectRatio,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: _items.length,
          itemBuilder: (context, index) => buildItem(_items[index]),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _items.length,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: buildItem(_items[index]),
      ),
    );
  }

  Map<String, dynamic> _buildItemProps(
    Map<String, String> mappedItem,
    Map<String, dynamic>? onRemoveAction,
  ) {
    return {
      'title': {'text': mappedItem['title']},
      'subtitle': {'text': mappedItem['subtitle']},
      'image': mappedItem['image'],
      'onTap': {
        'type': 'navigate',
        'route': mappedItem['route'],
      },
      if (onRemoveAction != null) 'onRemove': true,
      if (onRemoveAction != null) 'onRemoveAction': onRemoveAction,
      if (widget.children.isNotEmpty) 'children': widget.children,
    };
  }
}

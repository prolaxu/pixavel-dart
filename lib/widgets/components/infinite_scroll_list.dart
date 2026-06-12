import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../config/app_config.dart';
import '../../services/auth_session.dart';
import '../../utils/expression_resolver.dart';
import '../../utils/helpers.dart';
import '../../utils/item_mapping.dart';
import '../../providers/store_manager.dart';
import '../dynamic_widget_builder.dart';
import 'package:provider/provider.dart';

class InfiniteScrollListWidget extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const InfiniteScrollListWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    this.children = const [],
  });

  @override
  State<InfiniteScrollListWidget> createState() => _InfiniteScrollListWidgetState();
}

class _InfiniteScrollListWidgetState extends State<InfiniteScrollListWidget> {
  final List<dynamic> _items = [];
  final ScrollController _scrollController = ScrollController();
  bool _loading = false;
  bool _hasMore = true;
  int _page = 1;
  String? _error;
  final int _perPage = 20;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _fetchData();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_loading && _hasMore) {
        _fetchData();
      }
    }
  }

  Future<void> _fetchData() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      var dataSource = widget.props['dataSource'] as String;
      dataSource = ExpressionResolver.resolveValue(
        dataSource,
        storeManager: context.read<StoreManager>(),
        parameters: widget.parameters,
      ).toString();

      final separator = dataSource.contains('?') ? '&' : '?';
      final url = '$dataSource${separator}page=$_page&per_page=$_perPage';

      final authSession = context.read<AuthSession>();
      final fullUrl = widget.config.environment.resolveApiUrl(url);
      final response = await http.get(
        Uri.parse(fullUrl),
        headers: {
          'Content-Type': 'application/json',
          ...authSession.headers,
        },
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 200) {
        final jsonData = response.body.isNotEmpty ? jsonDecode(response.body) : {};
        final items = jsonData['data'] as List? ?? [];
        final meta = jsonData['meta'] as Map<String, dynamic>?;
        final currentPage = meta?['current_page'] as int? ?? _page;
        final lastPage = meta?['last_page'] as int? ?? 1;

        setState(() {
          _items.addAll(items);
          _page = currentPage + 1;
          _hasMore = currentPage < lastPage;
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

  @override
  Widget build(BuildContext context) {
    final itemType = widget.props['itemType'] as String? ?? 'DynamicCard';
    final itemMapping = widget.props['itemMapping'] as Map<String, dynamic>?;
    final hasCustomTemplate = widget.children.isNotEmpty;
    final itemTemplate = hasCustomTemplate ? widget.children.first as Map<String, dynamic> : null;

    return ListView.builder(
      controller: _scrollController,
      itemCount: _items.length + (_loading || _hasMore ? 1 : 0),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemBuilder: (context, index) {
        if (index >= _items.length) {
          return _loading
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                )
              : const SizedBox.shrink();
        }

        final item = _items[index];
        final itemData = item is Map<String, dynamic> ? item : <String, dynamic>{'value': item};

        if (hasCustomTemplate && itemTemplate != null) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DynamicWidgetBuilder.build(
              itemTemplate,
              context,
              widget.config,
              widget.parameters,
              itemData: itemData,
            ),
          );
        }

        if (itemMapping != null) {
          final mappedItem = ItemMapping.mapItem(item, itemMapping);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: DynamicWidgetBuilder.build(
              {
                'type': itemType,
                'props': {
                  'title': {'text': mappedItem['title']},
                  'subtitle': {'text': mappedItem['subtitle']},
                  'image': mappedItem['image'],
                  'onTap': {
                    'type': 'navigate',
                    'route': mappedItem['route'],
                  },
                },
              },
              context,
              widget.config,
              widget.parameters,
              itemData: itemData,
            ),
          );
        }

        return DynamicWidgetBuilder.build(
          {
            'type': itemType,
            'props': {},
          },
          context,
          widget.config,
          widget.parameters,
          itemData: itemData,
        );
      },
    );
  }
}

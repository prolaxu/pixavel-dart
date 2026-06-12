import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../services/auth_session.dart';
import '../../config/app_config.dart';
import '../../providers/item_data_scope.dart';
import '../../providers/store_manager.dart';
import '../dynamic_widget_builder.dart';

class RemoteDetail extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const RemoteDetail({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
  });

  @override
  State<RemoteDetail> createState() => _RemoteDetailState();
}

class _RemoteDetailState extends State<RemoteDetail> {
  Map<String, dynamic>? _item;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchData();
  }

  @override
  void didUpdateWidget(RemoteDetail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.props['dataSource'] != widget.props['dataSource'] ||
        oldWidget.parameters != widget.parameters) {
      _fetchData();
    }
  }

  Future<void> _fetchData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      var dataSource = widget.props['dataSource'] as String;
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
        final dataPath = widget.props['dataPath'] as String?;
        dynamic item = jsonData;
        if (dataPath != null) {
          for (final part in dataPath.split('.')) {
            item = item[part];
          }
        }
        setState(() {
          _item = Map<String, dynamic>.from(item as Map);
          _loading = false;
        });
      } else if (response.statusCode == 401) {
        if (mounted) {
          context.read<AuthSession>().clear();
          context.go(widget.config.environment.guestRedirectRoute);
        }
      } else {
        setState(() {
          _error = 'Failed to load details';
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
    final regex = RegExp(r'\{\{([^}]+)\}\}');
    var resolved = text.replaceAllMapped(regex, (match) {
      final expression = match.group(1)!;
      if (expression.startsWith('params.')) {
        final key = expression.substring(7);
        return widget.parameters[key] ?? '';
      }
      return storeManager.evaluateExpression('{{$expression}}');
    });
    return resolved;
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

    if (_error != null || _item == null) {
      final message =
          widget.props['errorMessage'] as String? ?? 'Unable to load item.';
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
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

    final item = _item!;
    return ItemDataScope(
      item: item,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widget.children.map((child) {
          return DynamicWidgetBuilder.build(
            child as Map<String, dynamic>,
            context,
            widget.config,
            widget.parameters,
            itemData: item,
          );
        }).toList(),
      ),
    );
  }
}

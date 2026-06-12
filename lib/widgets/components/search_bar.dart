import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../providers/store_manager.dart';

class SearchBarWidget extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;

  const SearchBarWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
  });

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> {
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stateKey = widget.props['stateKey'] as String?;
    final placeholder =
        widget.props['placeholder'] as String? ?? 'Search...';
    final filled = widget.props['filled'] as bool? ?? false;
    final submitRoute = widget.props['submitRoute'] as String?;

    if (stateKey != null &&
        stateKey.isNotEmpty &&
        stateKey.contains('{{')) {
      return Consumer<StoreManager>(
        builder: (context, storeManager, child) {
          final keyPath = stateKey.replaceAll('{{', '').replaceAll('}}', '');
          final parts = keyPath.split('.');
          final storeName = parts[1];
          final field = parts.sublist(2).join('.');
          final store = storeManager.getStore(storeName);
          final currentValue = store?.state[field]?.toString() ?? '';

          if (_controller.text != currentValue) {
            _controller.text = currentValue;
          }

          return _buildSearchField(
            context,
            (value) => storeManager.setValue(storeName, field, value),
            placeholder,
            filled,
            submitRoute,
          );
        },
      );
    }

    return _buildSearchField(
      context,
      (_) {},
      placeholder,
      filled,
      submitRoute,
    );
  }

  Widget _buildSearchField(
    BuildContext context,
    Function(String) onChanged,
    String placeholder,
    bool filled,
    String? submitRoute,
  ) {
    return TextField(
      controller: _controller,
      decoration: InputDecoration(
        hintText: placeholder,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            _controller.clear();
            onChanged('');
          },
        ),
        filled: filled,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      onSubmitted: (value) {
        onChanged(value);
        if (submitRoute != null) {
          context.go(submitRoute);
        }
      },
      onChanged: onChanged,
    );
  }
}

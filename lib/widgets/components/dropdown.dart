import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../providers/store_manager.dart';

class DropdownWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;

  const DropdownWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
  });

  @override
  Widget build(BuildContext context) {
    final options = List<String>.from(props['options'] ?? []);
    final initialValue = props['initialValue'] as String?;
    final label = props['label'] as String?;
    final stateKey = props['stateKey'] as String?;

    if (stateKey != null && stateKey.contains('{{')) {
      return Consumer<StoreManager>(
        builder: (context, storeManager, child) {
          final keyPath = stateKey.replaceAll('{{', '').replaceAll('}}', '');
          final parts = keyPath.split('.');
          final storeName = parts[1];
          final field = parts.sublist(2).join('.');
          final store = storeManager.getStore(storeName);
          final currentValue = store?.state[field]?.toString() ??
              initialValue ??
              (options.isNotEmpty ? options.first : '');

          return _buildDropdown(
            label: label,
            value: options.contains(currentValue)
                ? currentValue
                : (options.isNotEmpty ? options.first : null),
            options: options,
            onChanged: (value) {
              if (value != null) {
                storeManager.setValue(storeName, field, value);
              }
            },
          );
        },
      );
    }

    return _buildDropdown(
      label: label,
      value: initialValue ?? (options.isNotEmpty ? options.first : null),
      options: options,
      onChanged: (_) {},
    );
  }

  Widget _buildDropdown({
    required String? label,
    required String? value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey(value),
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            config.theme.shape['radiusMd'] ?? 12,
          ),
        ),
      ),
      initialValue: value,
      items: options.map((option) {
        return DropdownMenuItem(
          value: option,
          child: Text(
            option,
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        );
      }).toList(),
      selectedItemBuilder: (context) {
        return options.map((option) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Text(
              option,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          );
        }).toList();
      },
      onChanged: onChanged,
    );
  }
}

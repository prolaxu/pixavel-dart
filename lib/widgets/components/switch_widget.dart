import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/store_manager.dart';

class SwitchWidget extends StatefulWidget {
  final Map<String, dynamic> props;

  const SwitchWidget({super.key, required this.props});

  @override
  State<SwitchWidget> createState() => _SwitchWidgetState();
}

class _SwitchWidgetState extends State<SwitchWidget> {
  @override
  Widget build(BuildContext context) {
    final stateKey = widget.props['stateKey'] as String?;
    final initialValue = widget.props['initialValue'] as bool? ?? false;

    if (stateKey != null && stateKey.contains('{{')) {
      return Consumer<StoreManager>(
        builder: (context, storeManager, child) {
          final keyPath = stateKey.replaceAll('{{', '').replaceAll('}}', '');
          final parts = keyPath.split('.');
          final storeName = parts[1];
          final field = parts.sublist(2).join('.');
          final store = storeManager.getStore(storeName);
          final currentValue = store?.state[field] as bool? ?? initialValue;

          return Switch(
            value: currentValue,
            onChanged: (value) {
              storeManager.setValue(storeName, field, value);
            },
          );
        },
      );
    }

    return Switch(value: initialValue, onChanged: null);
  }
}

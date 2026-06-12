import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/app_config.dart';
import '../../providers/store_manager.dart';

class TextInputWidget extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;

  const TextInputWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
  });

  @override
  State<TextInputWidget> createState() => _TextInputWidgetState();
}

class _TextInputWidgetState extends State<TextInputWidget> {
  late TextEditingController _controller;
  bool _showError = false;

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
    final label = widget.props['label'] as String?;
    final placeholder = widget.props['placeholder'] as String?;
    final obscureText = widget.props['obscureText'] as bool? ?? false;
    final required = widget.props['required'] as bool? ?? false;
    final keyboardTypeStr = widget.props['keyboardType'] as String? ?? 'text';
    final stateKey = widget.props['stateKey'] as String?;

    final keyboardType = _resolveKeyboardType(keyboardTypeStr);

    if (stateKey != null && stateKey.contains('{{')) {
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

          return _buildField(
            label: label,
            placeholder: placeholder,
            obscureText: obscureText,
            required: required,
            keyboardType: keyboardType,
            onChanged: (value) {
              storeManager.setValue(storeName, field, value);
              if (_showError && value.isNotEmpty) {
                setState(() => _showError = false);
              }
            },
          );
        },
      );
    }

    return _buildField(
      label: label,
      placeholder: placeholder,
      obscureText: obscureText,
      required: required,
      keyboardType: keyboardType,
    );
  }

  Widget _buildField({
    String? label,
    String? placeholder,
    bool obscureText = false,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: _controller,
      decoration: InputDecoration(
        labelText: label != null && required ? '$label *' : label,
        hintText: placeholder,
        errorText: required && _showError && _controller.text.isEmpty
            ? 'This field is required'
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(
            widget.config.theme.shape['radiusMd'] ?? 12,
          ),
        ),
      ),
      keyboardType: keyboardType,
      obscureText: obscureText,
      onChanged: (value) {
        onChanged?.call(value);
        if (required && _showError && value.isNotEmpty) {
          setState(() => _showError = false);
        }
      },
      validator: required
          ? (value) {
              if (value == null || value.trim().isEmpty) {
                return 'This field is required';
              }
              return null;
            }
          : null,
      autovalidateMode: _showError
          ? AutovalidateMode.always
          : AutovalidateMode.onUserInteraction,
    );
  }

  TextInputType _resolveKeyboardType(String type) {
    switch (type) {
      case 'email':
        return TextInputType.emailAddress;
      case 'phone':
        return TextInputType.phone;
      case 'number':
        return TextInputType.number;
      default:
        return TextInputType.text;
    }
  }
}

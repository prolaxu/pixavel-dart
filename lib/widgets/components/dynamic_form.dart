import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../config/app_config.dart';
import '../../utils/action_handler.dart';

class DynamicFormWidget extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;
  final Map<String, dynamic>? itemData;

  const DynamicFormWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
    this.itemData,
  });

  @override
  State<DynamicFormWidget> createState() => _DynamicFormWidgetState();
}

class _DynamicFormWidgetState extends State<DynamicFormWidget> {
  final _formKey = GlobalKey<FormState>();
  bool _submitting = false;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final onSubmit = widget.props['onSubmit'] as Map<String, dynamic>?;
    if (onSubmit == null) return;

    setState(() => _submitting = true);
    try {
      await ActionHandler.execute(
        onSubmit,
        context,
        widget.config,
        widget.parameters,
        itemData: widget.itemData,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submitLabel = widget.props['submitLabel'] as String? ?? 'Submit';

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...widget.children.map((child) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: DynamicWidgetBuilder.build(
                  child as Map<String, dynamic>,
                  context,
                  widget.config,
                  widget.parameters,
                  itemData: widget.itemData,
                ),
              )),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(submitLabel),
          ),
        ],
      ),
    );
  }
}

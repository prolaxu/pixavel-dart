import 'package:flutter/material.dart';
import '../../config/app_config.dart';
import '../../providers/item_data_scope.dart';
import '../../utils/action_handler.dart';
import '../../utils/huge_icon_resolver.dart';

class DynamicButton extends StatefulWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;

  const DynamicButton({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
  });

  @override
  State<DynamicButton> createState() => _DynamicButtonState();
}

class _DynamicButtonState extends State<DynamicButton> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final labelConfig = widget.props['label'] as Map<String, dynamic>;
    final label = labelConfig['text'] as String;
    final action = widget.props['action'] as Map<String, dynamic>;
    final style = widget.props['style'] as String? ?? 'elevated';
    final disabled = widget.props['disabled'] as bool? ?? false;
    final iconName = HugeIconResolver.nameFromProps(widget.props['icon']);

    Widget labelWidget = iconName != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              HugeIconResolver.build(context, iconName, size: 16),
              const SizedBox(width: 6),
              Text(label),
            ],
          )
        : Text(label);

    final loadingWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 8),
        Text(label),
      ],
    );

    Future<void> onPressed() async {
      if (_loading || disabled) return;
      setState(() => _loading = true);
      try {
        await ActionHandler.execute(
          action,
          context,
          widget.config,
          widget.parameters,
          itemData: ItemDataScope.maybeOf(context),
        );
      } finally {
        if (mounted) {
          setState(() => _loading = false);
        }
      }
    }

    Widget button;

    switch (style) {
      case 'outlined':
        button = OutlinedButton(
          onPressed: (_loading || disabled) ? null : onPressed,
          child: _loading ? loadingWidget : labelWidget,
        );
        break;
      case 'text':
        button = TextButton(
          onPressed: (_loading || disabled) ? null : onPressed,
          child: _loading ? loadingWidget : labelWidget,
        );
        break;
      case 'chip':
        button = ActionChip(
          label: _loading ? loadingWidget : labelWidget,
          onPressed: (_loading || disabled) ? null : onPressed,
        );
        break;
      default:
        button = ElevatedButton(
          onPressed: (_loading || disabled) ? null : onPressed,
          child: _loading ? loadingWidget : labelWidget,
        );
    }

    return button;
  }
}

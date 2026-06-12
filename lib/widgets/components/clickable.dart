import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../config/app_config.dart';
import '../../utils/action_handler.dart';

class ClickableWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;
  final Map<String, dynamic>? itemData;

  const ClickableWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
    this.itemData,
  });

  @override
  Widget build(BuildContext context) {
    final action = props['action'] as Map<String, dynamic>?;

    Widget childWidget = children.isNotEmpty
        ? DynamicWidgetBuilder.build(
            children.first as Map<String, dynamic>,
            context,
            config,
            parameters,
            itemData: itemData,
          )
        : const SizedBox.shrink();

    if (action == null) return childWidget;

    return InkWell(
      onTap: () => ActionHandler.execute(
        action,
        context,
        config,
        parameters,
        itemData: itemData,
      ),
      borderRadius: BorderRadius.circular(8),
      child: childWidget,
    );
  }
}

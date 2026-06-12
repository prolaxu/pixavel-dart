import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../config/app_config.dart';

class CardWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final List<dynamic> children;
  final Map<String, dynamic>? itemData;

  const CardWidget({
    super.key,
    required this.props,
    required this.config,
    required this.children,
    this.itemData,
  });

  @override
  Widget build(BuildContext context) {
    final radius = config.theme.shape['radiusMd'] ?? 12;

    return Card(
      elevation: config.theme.elevation.toDouble(),
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      child: children.isNotEmpty
          ? DynamicWidgetBuilder.build(
              children.first as Map<String, dynamic>,
              context,
              config,
              const {},
              itemData: itemData,
            )
          : const SizedBox.shrink(),
    );
  }
}

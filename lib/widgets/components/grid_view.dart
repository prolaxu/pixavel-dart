import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../config/app_config.dart';

class GridViewWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;
  final Map<String, dynamic>? itemData;

  const GridViewWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
    this.itemData,
  });

  @override
  Widget build(BuildContext context) {
    final crossAxisCount = props['crossAxisCount'] as int? ?? 2;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: 0.8,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: children.length,
      itemBuilder: (context, index) => DynamicWidgetBuilder.build(
        children[index] as Map<String, dynamic>,
        context,
        config,
        parameters,
        itemData: itemData,
      ),
    );
  }
}

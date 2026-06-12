import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../config/app_config.dart';

class ModalWidget extends StatelessWidget {
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;
  final Map<String, dynamic>? itemData;

  const ModalWidget({
    super.key,
    required this.config,
    required this.parameters,
    required this.children,
    this.itemData,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: children.isNotEmpty
          ? DynamicWidgetBuilder.build(
              children.first as Map<String, dynamic>,
              context,
              config,
              parameters,
              itemData: itemData,
            )
          : const SizedBox.shrink(),
    );
  }

  static Future<void> showFromAction(
    BuildContext context,
    Map<String, dynamic> content,
    AppConfig config,
  ) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.all(16),
        child: SafeArea(
          child: DynamicWidgetBuilder.build(content, ctx, config, const {}),
        ),
      ),
    );
  }
}

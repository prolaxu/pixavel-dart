import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../config/app_config.dart';

class BottomSheetWidget extends StatelessWidget {
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;
  final Map<String, dynamic>? itemData;

  const BottomSheetWidget({
    super.key,
    required this.config,
    required this.parameters,
    required this.children,
    this.itemData,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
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
}

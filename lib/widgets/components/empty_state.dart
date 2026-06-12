import 'package:flutter/material.dart';
import '../dynamic_widget_builder.dart';
import '../../utils/huge_icon_resolver.dart';
import '../../config/app_config.dart';

class EmptyStateWidget extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;
  final List<dynamic> children;

  const EmptyStateWidget({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final message = props['message'] as String? ?? 'Nothing here.';
    final iconName = props['icon'] as String?;
    final subtitle = props['subtitle'] as String?;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconName != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: HugeIconResolver.build(context, iconName, size: 48),
              ),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
            ],
            if (children.isNotEmpty) ...[
              const SizedBox(height: 16),
              ...children.map((c) => DynamicWidgetBuilder.build(
                    c as Map<String, dynamic>,
                    context,
                    config,
                    parameters,
                  )),
            ],
          ],
        ),
      ),
    );
  }
}

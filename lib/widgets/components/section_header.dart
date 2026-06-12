import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../config/app_config.dart';
import '../../utils/helpers.dart';
import 'dynamic_text.dart';

class SectionHeader extends StatelessWidget {
  final Map<String, dynamic> props;
  final AppConfig config;
  final Map<String, String> parameters;

  const SectionHeader({
    super.key,
    required this.props,
    required this.config,
    required this.parameters,
  });

  @override
  Widget build(BuildContext context) {
    final titleConfig = props['title'] as Map<String, dynamic>;
    final actionLabelConfig = props['actionLabel'] as Map<String, dynamic>?;
    final actionRoute = props['actionRoute'] as String?;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildTitle(titleConfig),
        if (actionLabelConfig != null && actionRoute != null)
          GestureDetector(
            onTap: () => context.push(actionRoute),
            child: _buildActionLabel(actionLabelConfig),
          ),
      ],
    );
  }

  Widget _buildTitle(Map<String, dynamic> config) {
    final text = config['text'] as String;
    if (text.contains('{{')) {
      return DynamicText(template: text);
    }
    final styleConfig = config['style'] as Map<String, dynamic>?;
    return Text(
      text,
      style: TextStyle(
        fontSize: JsonHelpers.asDoubleOr(styleConfig?['size'], 20),
        fontWeight: styleConfig?['weight'] == 'bold'
            ? FontWeight.bold
            : FontWeight.normal,
        color: styleConfig?['color'] != null
            ? Color(
                int.parse(styleConfig!['color'].replaceFirst('#', '0xff')),
              )
            : null,
      ),
    );
  }

  Widget _buildActionLabel(Map<String, dynamic> config) {
    final text = config['text'] as String;
    final styleConfig = config['style'] as Map<String, dynamic>?;
    return Text(
      text,
      style: TextStyle(
        fontSize: JsonHelpers.asDoubleOr(styleConfig?['size'], 14),
        fontWeight: styleConfig?['weight'] == 'bold'
            ? FontWeight.bold
            : FontWeight.normal,
        color: styleConfig?['color'] != null
            ? Color(
                int.parse(styleConfig!['color'].replaceFirst('#', '0xff')),
              )
            : Colors.blue,
      ),
    );
  }
}

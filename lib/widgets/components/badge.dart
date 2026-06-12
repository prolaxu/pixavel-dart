import 'package:flutter/material.dart';
import '../../providers/item_data_scope.dart';
import '../../providers/store_manager.dart';
import 'dynamic_text.dart';

class BadgeWidget extends StatelessWidget {
  final Map<String, dynamic> props;

  const BadgeWidget({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    final label = props['label'] as Map<String, dynamic>;
    final text = label['text'] as String;
    final variant = props['variant'] as String? ?? 'primary';

    Color backgroundColor;
    Color textColor;

    switch (variant) {
      case 'success':
        backgroundColor = Colors.green;
        textColor = Colors.white;
        break;
      case 'error':
        backgroundColor = Colors.red;
        textColor = Colors.white;
        break;
      case 'warning':
        backgroundColor = Colors.orange;
        textColor = Colors.white;
        break;
      default:
        backgroundColor = Colors.grey[800]!;
        textColor = Colors.white;
    }

    Widget child;
    if (text.contains('{{')) {
      child = DynamicText(
        template: text,
        style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w500),
      );
    } else {
      child = Text(
        text,
        style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w500),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: child,
    );
  }
}

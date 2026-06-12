import 'package:flutter/material.dart';

class ErrorViewWidget extends StatelessWidget {
  final Map<String, dynamic> props;

  const ErrorViewWidget({super.key, required this.props});

  @override
  Widget build(BuildContext context) {
    final message = props['message'] as String? ?? 'An error occurred.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: Colors.red[300]),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey[700], fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

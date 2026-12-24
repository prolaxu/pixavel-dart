import 'package:flutter/material.dart';

/// A centred message in place of content: nothing found, or something went wrong.
class CenteredMessage extends StatelessWidget {
  const CenteredMessage(this.title, {this.message, this.icon, this.action, super.key});

  final String title;
  final String? message;
  final IconData? icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), muted = theme.colorScheme.onSurfaceVariant;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Icon(icon, size: 40, color: muted),
              ),
            Text(title, style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
            if (message != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  message!,
                  style: TextStyle(color: muted),
                  textAlign: TextAlign.center,
                ),
              ),
            if (action != null) Padding(padding: const EdgeInsets.only(top: 16), child: action),
          ],
        ),
      ),
    );
  }
}

class Loading extends StatelessWidget {
  const Loading({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()),
  );
}

import 'dart:math';

import 'package:flutter/material.dart';

/// Turns what PHP means into what the app looks like. Extend it to use the app's own
/// colours and type; by default it follows the Material theme, light and dark.
class PixavelTheme {
  const PixavelTheme();

  Color tone(BuildContext context, String? tone) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    return switch (tone) {
      'muted' => scheme.onSurfaceVariant,
      'primary' => scheme.primary,
      'success' => dark ? const Color(0xFF6FCF97) : const Color(0xFF1B7F4B),
      'warning' => dark ? const Color(0xFFF2C063) : const Color(0xFF9A5B00),
      'danger' => scheme.error,
      'info' => dark ? const Color(0xFF7FB8F5) : const Color(0xFF1F62B0),
      _ => scheme.onSurface,
    };
  }

  TextStyle text(BuildContext context, String? style) {
    final text = Theme.of(context).textTheme;
    return switch (style) {
          'heading' => text.headlineSmall,
          'title' => text.titleMedium,
          'subtitle' => text.titleSmall,
          'label' => text.labelLarge,
          'caption' => text.bodySmall,
          _ => text.bodyMedium,
        } ??
        const TextStyle();
  }

  /// A named space, or a number of its own.
  double space(String? space) => switch (space) {
    'xs' => 4,
    'sm' => 8,
    'md' => 16,
    'lg' => 24,
    'xl' => 32,
    _ => max(0, double.tryParse(space ?? '') ?? 0),
  };

  double get radius => 12;

  /// The colours that tell the series of a chart apart, always in this order. They were
  /// chosen so that people who are colour blind can tell each from the next; check that
  /// again if you change them.
  List<Color> series(BuildContext context) => Theme.of(context).brightness == Brightness.dark
      ? const [
          Color(0xFF338CED),
          Color(0xFFE76624),
          Color(0xFF00A888),
          Color(0xFFD28E05),
          Color(0xFFE24D8B),
          Color(0xFF0AAC23),
        ]
      : const [
          Color(0xFF257DE0),
          Color(0xFFF47230),
          Color(0xFF00B894),
          Color(0xFFF2A600),
          Color(0xFFEE7FAC),
          Color(0xFF008A17),
        ];
}

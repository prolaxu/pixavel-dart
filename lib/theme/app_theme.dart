import 'package:flutter/material.dart';
import '../config/app_config.dart';

class AppTheme {
  static ThemeData build(AppConfig config) {
    final colors = config.theme.colors;
    return ThemeData(
      primaryColor: _parseColor(colors['primary']),
      colorScheme: ColorScheme.light(
        primary: _parseColor(colors['primary']),
        secondary: _parseColor(colors['secondary']),
        error: _parseColor(colors['error']),
        surface: _parseColor(colors['surface']),
      ),
      scaffoldBackgroundColor: _parseColor(colors['background']),
      fontFamily: config.theme.typography['fontFamily'],
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _parseColor(colors['surface']),
        border: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
          borderSide: BorderSide(color: _parseColor(colors['border'])),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
          borderSide: BorderSide(color: _parseColor(colors['border'])),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius:
              BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
          borderSide: BorderSide(
            color: _parseColor(colors['primary']),
            width: 2,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _parseColor(colors['primary']),
          foregroundColor: _parseColor(colors['onPrimary']),
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _parseColor(colors['primary']),
          side: BorderSide(color: _parseColor(colors['primary'])),
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(config.theme.shape['radiusMd'] ?? 12),
          ),
        ),
      ),
    );
  }

  static Color _parseColor(String? hex) {
    if (hex == null) return Colors.blue;
    return Color(int.parse(hex.replaceFirst('#', '0xff')));
  }
}

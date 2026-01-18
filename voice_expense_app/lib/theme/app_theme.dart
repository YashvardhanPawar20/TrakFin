import 'package:flutter/material.dart';

class TrakFinTheme {
  static const Color background = Color(0xFF121212);
  static const Color surface = Color(0xFF1E1E1E);
  static const Color primary = Color(0xFF00FFF7); // Cyan / Aqua
  static const Color primaryVariant = Color(0xFF00B8D4);
  static const Color onPrimary = Colors.white;
  static const Color textPrimary = Color(0xFFEEEEEE);
  static const Color textSecondary = Color(0xFFB0BEC5);
  static const Color accentColor = primary; // Alias for consistency

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: background,
      primaryColor: primary,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: primaryVariant,
        surface: surface,
        // background: background - background is now surface in ColorScheme, or we omit if deprecated.
        // using just surface is fine, or we use `surface` parameter which maps to Material 3 constructs.
        // Actually, let's fix the CardTheme error first.
        onPrimary: onPrimary,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
      ),
      useMaterial3: true,
    );
  }
}

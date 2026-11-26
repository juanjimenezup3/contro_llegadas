import 'package:flutter/material.dart';

/// Tema visual sobrio y legible para la aplicación de escritorio en Windows.
abstract final class AppTheme {
  static ThemeData get lightTheme {
    const primaryColor = Color(0xFF1E3A5F);
    const backgroundColor = Color(0xFFF5F7FA);

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: backgroundColor,
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
    );
  }
}

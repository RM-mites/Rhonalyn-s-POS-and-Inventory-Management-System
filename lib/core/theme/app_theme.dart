import 'package:flutter/material.dart';

class AppColors {
  const AppColors._();

  static const Color blue = Color(0xFF22577A);
  static const Color blueDark = Color(0xFF173F5A);
  static const Color blueLight = Color(0xFF7FB3D5);
  static const Color brown = Color(0xFFA47148);
  static const Color brownDark = Color(0xFF6F4A2F);
  static const Color brownLight = Color(0xFFD9C2A7);
  static const Color cream = Color(0xFFF7F3EC);
  static const Color surface = Colors.white;
  static const Color textDark = Color(0xFF3E2C23);
  static const Color textMuted = Color(0xFF7A6A5F);
  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFED6C02);
  static const Color danger = Color(0xFFC62828);
  static const Color info = Color(0xFF1565C0);
}

class AppTheme {
  const AppTheme._();

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      brightness: Brightness.light,
    ).copyWith(
      primary: AppColors.blue,
      onPrimary: Colors.white,
      secondary: AppColors.brown,
      onSecondary: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.textDark,
      error: AppColors.danger,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.cream,
      inputDecorationTheme: const InputDecorationThemeData(
        isDense: true,
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.blue,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFFE4D9C8)),
    );
  }
}

import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.electricBlue,
      brightness: Brightness.light,
      primary: const Color(0xFF0B1F3A),
      secondary: AppColors.electricBlue,
      surface: AppColors.white,
    );

    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.white,
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0B1F3A),
        foregroundColor: AppColors.white,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.electricBlue,
          foregroundColor: AppColors.white,
        ),
      ),
      useMaterial3: true,
    );
  }

  static ThemeData get darkTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.electricBlue,
      brightness: Brightness.dark,
      primary: const Color(0xFF80B7FF),
      secondary: const Color(0xFF8DBBFF),
      surface: const Color(0xFF121E31),
    );

    return ThemeData(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: const Color(0xFF0A1220),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF121E31),
        foregroundColor: Color(0xFFE6EDF7),
      ),
      cardColor: const Color(0xFF121E31),
      dividerColor: const Color(0xFF2D3C53),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF19273D),
        hintStyle: const TextStyle(color: Color(0xFFA8B5C8)),
        labelStyle: const TextStyle(color: Color(0xFFE6EDF7)),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Color(0xFF2D3C53)),
          borderRadius: BorderRadius.circular(8),
        ),
        focusedBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: Color(0xFF80B7FF), width: 1.5),
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xFF121E31),
        surfaceTintColor: Colors.transparent,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.electricBlue,
          foregroundColor: AppColors.white,
        ),
      ),
      useMaterial3: true,
    );
  }
}

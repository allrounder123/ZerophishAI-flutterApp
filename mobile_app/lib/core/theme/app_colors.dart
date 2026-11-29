import 'package:flutter/material.dart';

abstract final class AppColors {
  static bool _isDarkMode = false;

  static void setDarkMode(bool value) {
    _isDarkMode = value;
  }

  static Color get navyBlue =>
      _isDarkMode ? const Color(0xFFE6EDF7) : const Color(0xFF0B1F3A);

  static const electricBlue = Color(0xFF2563EB);
  static const white = Color(0xFFFFFFFF);

  static Color get pageBackground =>
      _isDarkMode ? const Color(0xFF0A1220) : const Color(0xFFF6F8FC);
  static Color get surface =>
      _isDarkMode ? const Color(0xFF121E31) : const Color(0xFFFFFFFF);
  static Color get subtleSurface =>
      _isDarkMode ? const Color(0xFF19273D) : const Color(0xFFF8FAFD);
  static Color get border =>
      _isDarkMode ? const Color(0xFF2D3C53) : const Color(0xFFE0E6EF);
  static Color get muted =>
      _isDarkMode ? const Color(0xFFA8B5C8) : const Color(0xFF64748B);
  static Color get selectedSurface =>
      _isDarkMode ? const Color(0xFF202C47) : const Color(0xFFEFEDFF);
}

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';

class ThemeController extends ChangeNotifier {
  ThemeController._(this._preferences, this._isDarkMode) {
    AppColors.setDarkMode(_isDarkMode);
  }

  static const _preferenceKey = 'zerophish_dark_mode';

  final SharedPreferences _preferences;
  bool _isDarkMode;

  bool get isDarkMode => _isDarkMode;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  static Future<ThemeController> load() async {
    final preferences = await SharedPreferences.getInstance();
    return ThemeController._(
      preferences,
      preferences.getBool(_preferenceKey) ?? false,
    );
  }

  Future<void> setDarkMode(bool value) async {
    if (_isDarkMode == value) return;

    final previousValue = _isDarkMode;
    _isDarkMode = value;
    AppColors.setDarkMode(value);
    notifyListeners();

    try {
      final saved = await _preferences.setBool(_preferenceKey, value);
      if (!saved) {
        throw const ThemePreferenceException(
          'Could not save the appearance preference.',
        );
      }
    } catch (_) {
      _isDarkMode = previousValue;
      AppColors.setDarkMode(previousValue);
      notifyListeners();
      rethrow;
    }
  }
}

class ThemeControllerScope extends InheritedNotifier<ThemeController> {
  const ThemeControllerScope({
    required ThemeController super.notifier,
    required super.child,
    super.key,
  });

  static ThemeController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<ThemeControllerScope>();
    assert(scope != null, 'ThemeControllerScope is missing from the widget tree');
    return scope!.notifier!;
  }
}

class ThemePreferenceException implements Exception {
  const ThemePreferenceException(this.message);

  final String message;

  @override
  String toString() => message;
}

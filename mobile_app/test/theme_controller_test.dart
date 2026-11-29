import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerophish_mobile/core/theme/app_colors.dart';
import 'package:zerophish_mobile/core/theme/theme_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads and persists the app-wide dark theme preference', () async {
    SharedPreferences.setMockInitialValues({});

    final controller = await ThemeController.load();
    expect(controller.isDarkMode, isFalse);

    await controller.setDarkMode(true);
    expect(controller.themeMode, ThemeMode.dark);
    expect(AppColors.navyBlue, const Color(0xFFE6EDF7));
    expect(AppColors.surface, const Color(0xFF121E31));

    final restoredController = await ThemeController.load();
    expect(restoredController.isDarkMode, isTrue);
    expect(restoredController.themeMode, ThemeMode.dark);

    controller.dispose();
    restoredController.dispose();
  });
}

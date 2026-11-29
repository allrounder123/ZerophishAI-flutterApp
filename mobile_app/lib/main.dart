import 'package:flutter/material.dart';

import 'core/constants/app_constants.dart';
import 'core/navigation/app_route_observer.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/login_screen.dart';
import 'features/landing/landing_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeController = await ThemeController.load();

  runApp(
    ThemeControllerScope(
      notifier: themeController,
      child: const ZeroPhishApp(),
    ),
  );
}

class ZeroPhishApp extends StatelessWidget {
  const ZeroPhishApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = ThemeControllerScope.of(context);

    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => MaterialApp(
        title: AppConstants.appName,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeController.themeMode,
        navigatorObservers: [appRouteObserver],
        routes: {'/login': (_) => const LoginScreen()},
        initialRoute: '/',
        home: const LandingScreen(),
      ),
    );
  }
}


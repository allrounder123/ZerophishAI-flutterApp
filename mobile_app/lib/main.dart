import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'core/constants/app_constants.dart';
import 'core/navigation/app_routes.dart';
import 'core/navigation/app_route_observer.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/services/auth_service.dart';
import 'features/auth/auth_startup_gate.dart';
import 'features/auth/login_screen.dart';
import 'features/landing/landing_screen.dart';
import 'features/auth/registration_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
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
        initialRoute: kIsWeb ? Uri.base.path : AppRoutes.home,
        onGenerateRoute: _generateRoute,
        onGenerateInitialRoutes: _generateInitialRoutes,
      ),
    );
  }
}

List<Route<dynamic>> _generateInitialRoutes(String initialRoute) {
  return [_generateRoute(RouteSettings(name: initialRoute))];
}

Route<dynamic> _generateRoute(RouteSettings settings) {
  final path = _normalizeRoute(settings.name);
  final initialUser = settings.arguments;
  final routeSettings = RouteSettings(
    name: path,
    arguments: settings.arguments,
  );

  if (path == AppRoutes.home) {
    return MaterialPageRoute<void>(
      settings: routeSettings,
      builder: (_) => const LandingScreen(),
    );
  }
  if (path == AppRoutes.login) {
    return MaterialPageRoute<void>(
      settings: routeSettings,
      builder: (_) => const LoginScreen(),
    );
  }
  if (path == AppRoutes.signup) {
    return MaterialPageRoute<void>(
      settings: routeSettings,
      builder: (_) =>
          RegistrationScreen(returnToLoginOnBack: settings.arguments != false),
    );
  }

  return MaterialPageRoute<void>(
    settings: routeSettings,
    builder: (_) => AuthStartupGate(
      routeName: path,
      initialUser: initialUser is AuthUser ? initialUser : null,
    ),
  );
}

String _normalizeRoute(String? route) {
  final path = route?.replaceFirst(RegExp(r'/+$'), '');
  const knownRoutes = {
    AppRoutes.home,
    AppRoutes.signup,
    AppRoutes.login,
    AppRoutes.dashboard,
    AppRoutes.emailScan,
    AppRoutes.urlScanner,
    AppRoutes.scanHistory,
    AppRoutes.threatIntelligence,
    AppRoutes.reports,
    AppRoutes.settings,
    AppRoutes.upgradePlan,
  };
  return path == null || path.isEmpty || !knownRoutes.contains(path)
      ? AppRoutes.home
      : path;
}

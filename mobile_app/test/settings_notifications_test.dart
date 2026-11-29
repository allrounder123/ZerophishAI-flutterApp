import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/core/services/notification_preferences_service.dart';
import 'package:zerophish_mobile/core/theme/theme_controller.dart';
import 'package:zerophish_mobile/features/settings/settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('notification toggles save per-user preferences', (tester) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final authService = _SignedInAuthService();
    final preferencesService = _MemoryPreferencesService();
    SharedPreferences.setMockInitialValues({});
    final themeController = await ThemeController.load();
    addTearDown(authService.close);
    addTearDown(themeController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ThemeControllerScope(
          notifier: themeController,
          child: SettingsScreen(
            onNavigate: (_) {},
            authService: authService,
            notificationPreferencesService: preferencesService,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getCenter(find.text('Settings')).dx, closeTo(400, 1));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Notifications'));
    await tester.pumpAndSettle();

    expect(find.byType(Switch), findsNWidgets(2));
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(preferencesService.saved.securityAlertsEnabled, isFalse);

    await tester.tap(find.byType(Switch).last);
    await tester.pumpAndSettle();
    expect(preferencesService.saved.weeklyReportEnabled, isTrue);
  });
}

class _SignedInAuthService extends AuthService {
  _SignedInAuthService() : super(apiService: ApiService());

  @override
  Future<AuthUser?> validateSession() async => const AuthUser(
    id: 7,
    email: 'account@example.test',
    fullName: 'Account Owner',
    subscriptionPlan: 'Free',
  );
}

class _MemoryPreferencesService extends NotificationPreferencesService {
  _MemoryPreferencesService()
    : super(apiService: ApiService(), authService: AuthService());

  NotificationPreferences saved = const NotificationPreferences(
    securityAlertsEnabled: true,
    weeklyReportEnabled: false,
  );

  @override
  Future<NotificationPreferences> fetch() async => saved;

  @override
  Future<NotificationPreferences> update(
    NotificationPreferences preferences,
  ) async {
    saved = preferences;
    return saved;
  }
}

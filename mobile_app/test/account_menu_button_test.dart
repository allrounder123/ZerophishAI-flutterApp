import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/widgets/account_menu_button.dart';

void main() {
  test('parses subscription plan from the authenticated user response', () {
    final user = AuthUser.fromJson({
      'id': 42,
      'email': 'taylor@example.com',
      'full_name': 'Taylor Example',
      'subscription_plan': 'Pro',
    });

    expect(user.subscriptionPlan, 'Pro');
  });

  testWidgets('shows account details fetched for the authenticated user', (
    tester,
  ) async {
    final authService = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountMenuButton(
            authService: authService,
            onOpenSettings: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Account menu'));
    await tester.pumpAndSettle();

    expect(find.text('Taylor Example'), findsOneWidget);
    expect(find.text('taylor@example.com'), findsOneWidget);
    await tester.tap(find.text('Account information'));
    await tester.pumpAndSettle();

    expect(find.text('Account ID'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('Current plan'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
  });

  testWidgets('opens settings from the account menu', (tester) async {
    final authService = _FakeAuthService();
    var openedSettings = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountMenuButton(
            authService: authService,
            onOpenSettings: () => openedSettings = true,
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Account menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    expect(openedSettings, isTrue);
  });

  testWidgets('logout clears the session and returns to landing', (
    tester,
  ) async {
    final authService = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Text('landing screen'),
              AccountMenuButton(
                authService: authService,
                onOpenSettings: () {},
              ),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Account menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out').last);
    await tester.pumpAndSettle();

    expect(authService.loggedOut, isTrue);
    expect(find.text('landing screen'), findsOneWidget);
  });

  testWidgets('switch account clears the session and opens login', (
    tester,
  ) async {
    final authService = _FakeAuthService();

    await tester.pumpWidget(
      MaterialApp(
        routes: {'/login': (_) => const Scaffold(body: Text('login screen'))},
        home: Scaffold(
          body: AccountMenuButton(
            authService: authService,
            onOpenSettings: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.bySemanticsLabel('Account menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Switch account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(authService.loggedOut, isTrue);
    expect(find.text('login screen'), findsOneWidget);
  });
}

class _FakeAuthService extends AuthService {
  bool loggedOut = false;

  @override
  Future<AuthUser?> validateSession() async => const AuthUser(
    id: 42,
    email: 'taylor@example.com',
    fullName: 'Taylor Example',
    subscriptionPlan: 'Free',
  );

  @override
  Future<void> logout() async {
    loggedOut = true;
  }

  @override
  void close() {}
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/core/services/subscription_service.dart';
import 'package:zerophish_mobile/features/plans/upgrade_plan_screen.dart';

const _freePlan = SubscriptionPlan(
  id: 'Free',
  name: 'Free',
  monthlyPrice: 0,
  currency: 'USD',
  scanLimit: 100,
  scanTypes: ['URL', 'Email'],
  features: ['URL and email scanning', 'Dashboard and scan history'],
);

void main() {
  testWidgets('compares server plans and does not simulate an upgrade', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final service = _FakeSubscriptionService();

    await tester.pumpWidget(
      MaterialApp(home: UpgradePlanScreen(subscriptionService: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Current plan: Free'), findsOneWidget);
    expect(find.text('Free'), findsWidgets);
    expect(find.text('Pro'), findsWidgets);
    expect(find.text('Enterprise'), findsWidgets);
    expect(find.text('\$9.99 / month'), findsOneWidget);
    expect(find.text('2,000 scans per month'), findsWidgets);

    await tester.ensureVisible(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upgrade to Pro'));
    await tester.pumpAndSettle();

    expect(find.text('Pro plan details'), findsOneWidget);
    expect(
      find.textContaining('Payment integration is coming soon.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('your current plan will remain Free'),
      findsOneWidget,
    );

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Current plan: Free'), findsOneWidget);
  });
}

class _FakeSubscriptionService extends SubscriptionService {
  _FakeSubscriptionService()
    : super(
        apiService: _mockApiService(),
        authService: AuthService(apiService: _mockApiService()),
      );

  static const _plans = [
    _freePlan,
    SubscriptionPlan(
      id: 'Pro',
      name: 'Pro',
      monthlyPrice: 9.99,
      currency: 'USD',
      scanLimit: 2000,
      scanTypes: ['URL', 'Email', 'Message'],
      features: ['Message scanning', '2,000 scans per month'],
    ),
    SubscriptionPlan(
      id: 'Enterprise',
      name: 'Enterprise',
      monthlyPrice: 49.99,
      currency: 'USD',
      scanLimit: 10000,
      scanTypes: ['URL', 'Email', 'Message'],
      features: ['10,000 scans per month'],
    ),
  ];

  @override
  Future<List<SubscriptionPlan>> fetchPlans() async => _plans;

  @override
  Future<SubscriptionOverview> fetchCurrentSubscription() async =>
      const SubscriptionOverview(
        currentPlan: _freePlan,
        scansUsed: 8,
        scanLimit: 100,
        scansRemaining: 92,
        periodStart: '2026-11-01T00:00:00+00:00',
        periodEnd: '2026-12-01T00:00:00+00:00',
      );
}

ApiService _mockApiService() =>
    ApiService(client: MockClient((_) async => http.Response('{}', 200)));

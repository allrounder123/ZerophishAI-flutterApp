import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/core/services/notification_preferences_service.dart';
import 'package:zerophish_mobile/core/services/subscription_service.dart';
import 'package:zerophish_mobile/features/dashboard/dashboard_screen.dart';
import 'package:zerophish_mobile/features/dashboard/dashboard_service.dart';

const _freePlan = SubscriptionPlan(
  id: 'Free',
  name: 'Free',
  monthlyPrice: 0,
  currency: 'USD',
  scanLimit: 100,
  scanTypes: ['URL', 'Email'],
  features: ['URL and email scanning'],
);
const _proPlan = SubscriptionPlan(
  id: 'Pro',
  name: 'Pro',
  monthlyPrice: 9.99,
  currency: 'USD',
  scanLimit: 2000,
  scanTypes: ['URL', 'Email', 'Message'],
  features: ['Message scanning'],
);

void main() {
  const recentScan = DashboardScan(
    id: 27,
    content: 'https://real-scan.example/path',
    scanType: 'URL',
    riskScore: 96,
    result: 'High Risk',
    scannedAt: '4m ago',
  );
  const highRiskScan = DashboardHighRiskScan(
    id: 27,
    content: 'https://real-scan.example/path',
    scanType: 'URL',
    result: 'High Risk',
    scannedAt: '4m ago',
  );
  const stats = DashboardStats(
    total: 1,
    highRisk: 1,
    mediumRisk: 0,
    lowRisk: 0,
    safe: 0,
    typeBreakdown: DashboardTypeBreakdown(urls: 1, emails: 0, messages: 0),
    latestScan: null,
    recentScans: [recentScan],
    recentHighRisk: [highRiskScan],
  );

  testWidgets('recent scans render backend records and open scan history', (
    tester,
  ) async {
    _setMobileViewport(tester);
    final navigatedSections = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          dashboardService: _FakeDashboardService(stats),
          notificationPreferencesService:
              _FakeNotificationPreferencesService(enabled: true),
          subscriptionService: _FakeSubscriptionService(),
          onNavigate: navigatedSections.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('https://real-scan.example/path'), findsNWidgets(2));
    await tester.tap(find.text('View all').first);

    expect(navigatedSections, ['Scan History']);
  });

  testWidgets('security alert preferences hide alerts when disabled', (
    tester,
  ) async {
    _setMobileViewport(tester);

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          dashboardService: _FakeDashboardService(stats),
          notificationPreferencesService:
              _FakeNotificationPreferencesService(enabled: false),
          subscriptionService: _FakeSubscriptionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();

    expect(
      find.text('High-risk scan alerts are turned off for this account.'),
      findsOneWidget,
    );
    expect(find.text('Alerts from your saved high-risk scan records.'), findsNothing);
  });

  testWidgets('extension Learn more opens the existing installation guide', (
    tester,
  ) async {
    _setMobileViewport(tester);
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final launchedUrls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') {
            launchedUrls.add((call.arguments as Map)['url'] as String);
            return true;
          }
          return false;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(dashboardService: _FakeDashboardService(stats)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Learn more'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Learn more'));
    await tester.pumpAndSettle();

    expect(launchedUrls, ['http://127.0.0.1:8000/install-extension']);
  });

  testWidgets('notifications show actual high-risk scan records', (
    tester,
  ) async {
    _setMobileViewport(tester);
    final navigatedSections = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          dashboardService: _FakeDashboardService(stats),
          notificationPreferencesService:
              _FakeNotificationPreferencesService(enabled: true),
          subscriptionService: _FakeSubscriptionService(),
          onNavigate: navigatedSections.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();

    expect(find.text('Security alerts'), findsOneWidget);
    expect(
      find.text('Alerts from your saved high-risk scan records.'),
      findsOneWidget,
    );
    expect(find.text('https://real-scan.example/path'), findsNWidgets(3));

    await tester.tap(find.text('View scan history'));
    expect(navigatedSections, ['Scan History']);
  });

  testWidgets('Help Center opens the existing website FAQ', (tester) async {
    _setMobileViewport(tester);
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final launchedUrls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') {
            launchedUrls.add((call.arguments as Map)['url'] as String);
            return true;
          }
          return false;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          dashboardService: _FakeDashboardService(stats),
          subscriptionService: _FakeSubscriptionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    expect(find.text('Free plan'), findsOneWidget);
    expect(find.text('1 / 100 scans used this month'), findsOneWidget);
    await tester.ensureVisible(find.text('Need Help?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Need Help?'));
    await tester.pumpAndSettle();

    expect(launchedUrls, ['http://127.0.0.1:8000/info/faq']);
  });

  testWidgets('sidebar plan action opens the plan comparison page', (
    tester,
  ) async {
    _setMobileViewport(tester);

    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          dashboardService: _FakeDashboardService(stats),
          subscriptionService: _FakeSubscriptionService(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View plans'));
    await tester.pumpAndSettle();

    expect(find.text('Plans & billing'), findsOneWidget);
    expect(find.text('Current plan: Free'), findsOneWidget);
  });
}

class _FakeDashboardService extends DashboardService {
  _FakeDashboardService(DashboardStats stats)
    : _stats = stats,
      super(
        apiService: _mockApiService(),
        authService: AuthService(apiService: _mockApiService()),
      );

  final DashboardStats _stats;

  @override
  Future<DashboardStats> fetchStats() async => _stats;
}

class _FakeSubscriptionService extends SubscriptionService {
  _FakeSubscriptionService()
    : super(apiService: _mockApiService(), authService: AuthService());

  @override
  Future<List<SubscriptionPlan>> fetchPlans() async => [_freePlan, _proPlan];

  @override
  Future<SubscriptionOverview> fetchCurrentSubscription() async =>
      const SubscriptionOverview(
        currentPlan: _freePlan,
        scansUsed: 1,
        scanLimit: 100,
        scansRemaining: 99,
        periodStart: '2026-11-01T00:00:00+00:00',
        periodEnd: '2026-12-01T00:00:00+00:00',
      );
}

class _FakeNotificationPreferencesService
    extends NotificationPreferencesService {
  _FakeNotificationPreferencesService({required this.enabled})
    : super(apiService: _mockApiService(), authService: AuthService());

  final bool enabled;

  @override
  Future<NotificationPreferences> fetch() async =>
      NotificationPreferences(
        securityAlertsEnabled: enabled,
        weeklyReportEnabled: false,
      );
}

ApiService _mockApiService() =>
    ApiService(client: MockClient((_) async => http.Response('{}', 200)));

void _setMobileViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

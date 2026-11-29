import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/features/dashboard/dashboard_service.dart';
import 'package:zerophish_mobile/features/history/scan_history_service.dart';
import 'package:zerophish_mobile/features/reports/reports_screen.dart';
import 'package:zerophish_mobile/features/reports/reports_service.dart';

void main() {
  const stats = DashboardStats(
    total: 7,
    highRisk: 2,
    mediumRisk: 1,
    lowRisk: 0,
    safe: 4,
    typeBreakdown: DashboardTypeBreakdown(urls: 4, emails: 3, messages: 0),
    latestScan: null,
    recentScans: [],
    recentHighRisk: [],
  );
  const scans = [
    ScanHistoryRecord(
      id: 8,
      content: 'https://real-user.example/login',
      scanType: 'URL',
      riskScore: 92,
      result: 'High Risk',
      details: 'Credential theft indicators',
      scannedAt: '2026-11-27T10:00:00Z',
    ),
  ];

  testWidgets('renders backend statistics and downloads real scan records', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? downloadedName;
    String? downloadedCsv;
    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(
          onNavigate: (_) {},
          reportsService: _FakeReportsService(stats, scans),
          reportDownloader: (String name, Uint8List bytes) async {
            downloadedName = name;
            downloadedCsv = utf8.decode(bytes);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getCenter(find.text('Generated Reports')).dx, closeTo(400, 1));
    expect(find.text('7'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('No scheduled reports'), findsOneWidget);

    await tester.tap(find.text('New Report'));
    await tester.pumpAndSettle();

    expect(downloadedName, startsWith('ZeroPhish_Scan_Report_'));
    expect(downloadedCsv, contains('https://real-user.example/login'));
    expect(downloadedCsv, contains('Credential theft indicators'));
    expect(downloadedCsv, isNot(contains('1,284')));
  });
}

class _FakeReportsService extends ReportsService {
  _FakeReportsService(this._stats, this._scans)
    : super(
        dashboardService: _UnusedDashboardService(),
        scanHistoryService: _UnusedScanHistoryService(),
      );

  final DashboardStats _stats;
  final List<ScanHistoryRecord> _scans;

  @override
  Future<DashboardStats> fetchStats() async => _stats;

  @override
  Future<List<ScanHistoryRecord>> fetchScans({int limit = 500}) async =>
      _scans;
}

class _UnusedDashboardService extends DashboardService {
  _UnusedDashboardService()
    : super(apiService: ApiService(), authService: AuthService());
}

class _UnusedScanHistoryService extends ScanHistoryService {
  _UnusedScanHistoryService()
    : super(apiService: ApiService(), authService: AuthService());
}

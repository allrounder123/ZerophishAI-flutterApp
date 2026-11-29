import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/features/dashboard/dashboard_service.dart';

void main() {
  test(
    'fetches and parses actual dashboard scan records with the saved token',
    () async {
      final apiService = ApiService(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/dashboard/stats');
          expect(request.headers['authorization'], 'Bearer saved-token');

          return http.Response(
            jsonEncode({
              'total': 1,
              'high_risk': 1,
              'medium_risk': 0,
              'low_risk': 0,
              'safe': 0,
              'type_breakdown': {'urls': 1, 'emails': 0, 'messages': 0},
              'latest_scan': null,
              'recent_scans': [
                {
                  'id': 27,
                  'content': 'https://saved-scan.example/path',
                  'scan_type': 'URL',
                  'risk_score': 96,
                  'result': 'High Risk',
                  'scanned_at': '4m ago',
                },
              ],
              'recent_high_risk': [
                {
                  'id': 27,
                  'content': 'https://saved-scan.example/path',
                  'scan_type': 'URL',
                  'result': 'High Risk',
                  'scanned_at': '4m ago',
                },
              ],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );
      final authService = _TokenAuthService(apiService);
      addTearDown(authService.close);
      final service = DashboardService(
        apiService: apiService,
        authService: authService,
      );

      final stats = await service.fetchStats();

      expect(stats.recentScans, hasLength(1));
      expect(stats.recentScans.single.id, 27);
      expect(
        stats.recentScans.single.content,
        'https://saved-scan.example/path',
      );
      expect(stats.recentHighRisk.single.result, 'High Risk');
    },
  );
}

class _TokenAuthService extends AuthService {
  _TokenAuthService(ApiService apiService) : super(apiService: apiService);

  @override
  Future<String?> readAccessToken() async => 'saved-token';
}

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/features/history/scan_history_service.dart';

void main() {
  test('loads authenticated user scan records with the requested limit', () async {
    final apiService = ApiService(
      client: MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/scans');
        expect(request.url.queryParameters, {'limit': '100'});
        expect(request.headers['authorization'], 'Bearer saved-token');
        return http.Response(
          jsonEncode([
            {
              'id': 42,
              'content': 'https://account.example/sign-in',
              'scan_type': 'URL',
              'risk_score': 88,
              'result': 'High Risk',
              'details': 'Suspicious sign-in domain',
              'scanned_at': '4m ago',
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final authService = _TokenAuthService(apiService);
    addTearDown(authService.close);
    final service = ScanHistoryService(
      apiService: apiService,
      authService: authService,
    );

    final records = await service.fetchHistory();

    expect(records, hasLength(1));
    expect(records.single.id, 42);
    expect(records.single.content, 'https://account.example/sign-in');
    expect(records.single.result, 'High Risk');
  });
}

class _TokenAuthService extends AuthService {
  _TokenAuthService(ApiService apiService) : super(apiService: apiService);

  @override
  Future<String?> readAccessToken() async => 'saved-token';
}

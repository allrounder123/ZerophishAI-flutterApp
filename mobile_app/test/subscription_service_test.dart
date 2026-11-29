import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/core/services/subscription_service.dart';

void main() {
  test('loads plan catalog and authenticated subscription data', () async {
    final apiService = ApiService(
      baseUrl: 'https://api.example.test',
      client: MockClient((request) async {
        if (request.url.path == '/api/plans') {
          expect(request.headers['authorization'], isNull);
          return http.Response(
            jsonEncode({
              'plans': [_planJson('Free', 0, 100)],
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        expect(request.url.path, '/api/subscription');
        expect(request.headers['authorization'], 'Bearer saved-token');
        return http.Response(
          jsonEncode({
            'current_plan': _planJson('Free', 0, 100),
            'scans_used': 12,
            'scan_limit': 100,
            'scans_remaining': 88,
            'period_start': '2026-11-01T00:00:00+00:00',
            'period_end': '2026-12-01T00:00:00+00:00',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final authService = _TokenAuthService(apiService);
    addTearDown(authService.close);
    final service = SubscriptionService(
      apiService: apiService,
      authService: authService,
    );

    final plans = await service.fetchPlans();
    final current = await service.fetchCurrentSubscription();

    expect(plans.single.name, 'Free');
    expect(plans.single.scanLimit, 100);
    expect(current.currentPlan.id, 'Free');
    expect(current.scansUsed, 12);
    expect(current.scansRemaining, 88);
  });
}

Map<String, Object> _planJson(String name, double price, int scanLimit) => {
  'id': name,
  'name': name,
  'price_monthly': price,
  'currency': 'USD',
  'scan_limit': scanLimit,
  'scan_types': ['URL', 'Email'],
  'features': ['URL and email scanning'],
};

class _TokenAuthService extends AuthService {
  _TokenAuthService(ApiService apiService) : super(apiService: apiService);

  @override
  Future<String?> readAccessToken() async => 'saved-token';
}

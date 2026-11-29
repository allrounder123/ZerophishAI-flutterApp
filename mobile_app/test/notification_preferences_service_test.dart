import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/core/services/notification_preferences_service.dart';

void main() {
  test('loads and saves authenticated user notification preferences', () async {
    final apiService = ApiService(
      client: MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer saved-token');
        if (request.method == 'GET') {
          expect(request.url.path, '/api/settings/notifications');
          return http.Response(
            jsonEncode({
              'security_alerts_enabled': true,
              'weekly_report_enabled': false,
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }

        expect(request.method, 'PUT');
        expect(request.url.path, '/api/settings/notifications');
        expect(
          jsonDecode(request.body),
          {
            'security_alerts_enabled': false,
            'weekly_report_enabled': true,
          },
        );
        return http.Response(
          request.body,
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final authService = _TokenAuthService(apiService);
    addTearDown(authService.close);
    final service = NotificationPreferencesService(
      apiService: apiService,
      authService: authService,
    );

    final loaded = await service.fetch();
    expect(loaded.securityAlertsEnabled, isTrue);
    expect(loaded.weeklyReportEnabled, isFalse);

    final saved = await service.update(
      const NotificationPreferences(
        securityAlertsEnabled: false,
        weeklyReportEnabled: true,
      ),
    );
    expect(saved.securityAlertsEnabled, isFalse);
    expect(saved.weeklyReportEnabled, isTrue);
  });
}

class _TokenAuthService extends AuthService {
  _TokenAuthService(ApiService apiService) : super(apiService: apiService);

  @override
  Future<String?> readAccessToken() async => 'saved-token';
}

import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_service.dart';
import 'auth_service.dart';

class NotificationPreferencesService {
  const NotificationPreferencesService({
    required this.apiService,
    required this.authService,
  });

  final ApiService apiService;
  final AuthService authService;

  Future<NotificationPreferences> fetch() async {
    final token = await _requireToken();
    try {
      return NotificationPreferences.fromJson(
        await apiService.get(
          '/api/settings/notifications',
          bearerToken: token,
        ),
      );
    } on ApiException catch (error) {
      await _handleApiError(error);
      throw NotificationPreferencesServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on SocketException {
      throw const NotificationPreferencesServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const NotificationPreferencesServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }

  Future<NotificationPreferences> update(
    NotificationPreferences preferences,
  ) async {
    final token = await _requireToken();
    try {
      return NotificationPreferences.fromJson(
        await apiService.put(
          '/api/settings/notifications',
          body: preferences.toJson(),
          bearerToken: token,
        ),
      );
    } on ApiException catch (error) {
      await _handleApiError(error);
      throw NotificationPreferencesServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on SocketException {
      throw const NotificationPreferencesServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const NotificationPreferencesServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }

  Future<String> _requireToken() async {
    try {
      final token = await authService.readAccessToken();
      if (token == null || token.trim().isEmpty) {
        throw const NotificationPreferencesServiceException(
          'Your session has expired. Please log in again.',
          statusCode: 401,
        );
      }
      return token;
    } on AuthServiceException catch (error) {
      throw NotificationPreferencesServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    }
  }

  Future<void> _handleApiError(ApiException error) async {
    if (error.statusCode != 401) return;
    try {
      await authService.logout();
    } on AuthServiceException catch (logoutError) {
      throw NotificationPreferencesServiceException(
        '${error.message} ${logoutError.message}',
        statusCode: 401,
      );
    }
  }
}

class NotificationPreferences {
  const NotificationPreferences({
    required this.securityAlertsEnabled,
    required this.weeklyReportEnabled,
  });

  final bool securityAlertsEnabled;
  final bool weeklyReportEnabled;

  Map<String, bool> toJson() => {
    'security_alerts_enabled': securityAlertsEnabled,
    'weekly_report_enabled': weeklyReportEnabled,
  };

  factory NotificationPreferences.fromJson(Object? json) {
    if (json is! Map<String, dynamic> ||
        json['security_alerts_enabled'] is! bool ||
        json['weekly_report_enabled'] is! bool) {
      throw const NotificationPreferencesServiceException(
        'The server returned invalid notification preferences.',
      );
    }
    return NotificationPreferences(
      securityAlertsEnabled: json['security_alerts_enabled'] as bool,
      weeklyReportEnabled: json['weekly_report_enabled'] as bool,
    );
  }
}

class NotificationPreferencesServiceException implements Exception {
  const NotificationPreferencesServiceException(
    this.message, {
    this.statusCode,
  });

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_service.dart';
import 'auth_service.dart';

class SubscriptionService {
  const SubscriptionService({
    required this.apiService,
    required this.authService,
  });

  final ApiService apiService;
  final AuthService authService;

  Future<List<SubscriptionPlan>> fetchPlans() async {
    try {
      final response = await apiService.get('/api/plans');
      if (response is! Map<String, dynamic>) {
        throw const SubscriptionServiceException(
          'The server returned an invalid plan catalog.',
        );
      }

      final plansData = response['plans'];
      if (plansData is! List<Object?>) {
        throw const SubscriptionServiceException(
          'The server returned an invalid plan list.',
        );
      }
      return plansData
          .map((plan) => SubscriptionPlan.fromJson(_asMap(plan, 'plan')))
          .toList(growable: false);
    } on ApiException catch (error) {
      throw SubscriptionServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on SocketException {
      throw const SubscriptionServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const SubscriptionServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }

  Future<SubscriptionOverview> fetchCurrentSubscription() async {
    try {
      final token = await authService.readAccessToken();
      if (token == null || token.trim().isEmpty) {
        throw const SubscriptionServiceException(
          'Your session has expired. Please log in again.',
          statusCode: 401,
        );
      }

      final response = await apiService.get(
        '/api/subscription',
        bearerToken: token,
      );
      return SubscriptionOverview.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 401) await authService.logout();
      throw SubscriptionServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on AuthServiceException catch (error) {
      throw SubscriptionServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on SocketException {
      throw const SubscriptionServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const SubscriptionServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }
}

class SubscriptionPlan {
  const SubscriptionPlan({
    required this.id,
    required this.name,
    required this.monthlyPrice,
    required this.currency,
    required this.scanLimit,
    required this.scanTypes,
    required this.features,
  });

  final String id;
  final String name;
  final double monthlyPrice;
  final String currency;
  final int scanLimit;
  final List<String> scanTypes;
  final List<String> features;

  factory SubscriptionPlan.fromJson(Map<String, dynamic> json) {
    final id = _asString(json['id'], 'plan.id');
    final name = _asString(json['name'], 'plan.name');
    final price = json['price_monthly'];
    final currency = _asString(json['currency'], 'plan.currency');
    final scanTypes = _asStringList(json['scan_types'], 'plan.scan_types');
    final features = _asStringList(json['features'], 'plan.features');
    final scanLimit = _asInt(json['scan_limit'], 'plan.scan_limit');
    if (price is! num || price < 0 || scanLimit <= 0) {
      throw const SubscriptionServiceException(
        'The server returned invalid plan pricing or scan limits.',
      );
    }

    return SubscriptionPlan(
      id: id,
      name: name,
      monthlyPrice: price.toDouble(),
      currency: currency,
      scanLimit: scanLimit,
      scanTypes: scanTypes,
      features: features,
    );
  }
}

class SubscriptionOverview {
  const SubscriptionOverview({
    required this.currentPlan,
    required this.scansUsed,
    required this.scanLimit,
    required this.scansRemaining,
    required this.periodStart,
    required this.periodEnd,
  });

  final SubscriptionPlan currentPlan;
  final int scansUsed;
  final int scanLimit;
  final int scansRemaining;
  final String periodStart;
  final String periodEnd;

  factory SubscriptionOverview.fromJson(Object? json) {
    final data = _asMap(json, 'subscription response');
    return SubscriptionOverview(
      currentPlan: SubscriptionPlan.fromJson(
        _asMap(data['current_plan'], 'current plan'),
      ),
      scansUsed: _asInt(data['scans_used'], 'scans_used'),
      scanLimit: _asInt(data['scan_limit'], 'scan_limit'),
      scansRemaining: _asInt(data['scans_remaining'], 'scans_remaining'),
      periodStart: _asString(data['period_start'], 'period_start'),
      periodEnd: _asString(data['period_end'], 'period_end'),
    );
  }
}

class SubscriptionServiceException implements Exception {
  const SubscriptionServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

Map<String, dynamic> _asMap(Object? value, String field) {
  if (value is Map<String, dynamic>) return value;
  throw SubscriptionServiceException(
    'The server returned an invalid $field object.',
  );
}

String _asString(Object? value, String field) {
  if (value is String) return value;
  throw SubscriptionServiceException(
    'The server returned an invalid $field value.',
  );
}

int _asInt(Object? value, String field) {
  if (value is int) return value;
  throw SubscriptionServiceException(
    'The server returned an invalid $field value.',
  );
}

List<String> _asStringList(Object? value, String field) {
  if (value is List<Object?> && value.every((item) => item is String)) {
    return value.cast<String>();
  }
  throw SubscriptionServiceException(
    'The server returned an invalid $field list.',
  );
}

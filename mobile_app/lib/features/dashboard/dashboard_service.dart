import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';

class DashboardService {
  const DashboardService({
    required this.apiService,
    required this.authService,
  });

  final ApiService apiService;
  final AuthService authService;

  Future<DashboardStats> fetchStats() async {
    final token = await authService.readAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw const DashboardServiceException(
        'Your session has expired. Please log in again.',
        statusCode: 401,
      );
    }

    try {
      final response = await apiService.get(
        '/api/dashboard/stats',
        bearerToken: token,
      );
      return DashboardStats.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 401) await authService.logout();
      throw DashboardServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on AuthServiceException catch (error) {
      throw DashboardServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on SocketException {
      throw const DashboardServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const DashboardServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }
}

class DashboardStats {
  const DashboardStats({
    required this.total,
    required this.highRisk,
    required this.mediumRisk,
    required this.lowRisk,
    required this.safe,
    required this.typeBreakdown,
    required this.latestScan,
    required this.recentScans,
    required this.recentHighRisk,
  });

  final int total;
  final int highRisk;
  final int mediumRisk;
  final int lowRisk;
  final int safe;
  final DashboardTypeBreakdown typeBreakdown;
  final DashboardLatestScan? latestScan;
  final List<DashboardScan> recentScans;
  final List<DashboardHighRiskScan> recentHighRisk;

  int get threatCount => highRisk + mediumRisk + lowRisk;

  int get detectionRate =>
      total == 0 ? 0 : (threatCount * 100 / total).round();

  factory DashboardStats.fromJson(Object? json) {
    final data = _asMap(json, 'dashboard response');
    final typeBreakdown = DashboardTypeBreakdown.fromJson(
      data['type_breakdown'],
    );
    final latestScanData = data['latest_scan'];
    final latestScan = latestScanData == null
        ? null
        : DashboardLatestScan.fromJson(
            _asMap(latestScanData, 'latest_scan'),
          );
    final recentScans = _asList(data['recent_scans'], 'recent_scans')
        .map((item) => DashboardScan.fromJson(_asMap(item, 'recent scan')))
        .toList(growable: false);
    final recentHighRisk = _asList(
      data['recent_high_risk'],
      'recent_high_risk',
    ).map(
      (item) => DashboardHighRiskScan.fromJson(
        _asMap(item, 'recent high-risk scan'),
      ),
    ).toList(growable: false);

    return DashboardStats(
      total: _asInt(data['total'], 'total'),
      highRisk: _asInt(data['high_risk'], 'high_risk'),
      mediumRisk: _asInt(data['medium_risk'], 'medium_risk'),
      lowRisk: _asInt(data['low_risk'], 'low_risk'),
      safe: _asInt(data['safe'], 'safe'),
      typeBreakdown: typeBreakdown,
      latestScan: latestScan,
      recentScans: recentScans,
      recentHighRisk: recentHighRisk,
    );
  }
}

class DashboardTypeBreakdown {
  const DashboardTypeBreakdown({
    required this.urls,
    required this.emails,
    required this.messages,
  });

  final int urls;
  final int emails;
  final int messages;

  factory DashboardTypeBreakdown.fromJson(Object? json) {
    final data = _asMap(json, 'type_breakdown');
    return DashboardTypeBreakdown(
      urls: _asInt(data['urls'], 'type_breakdown.urls'),
      emails: _asInt(data['emails'], 'type_breakdown.emails'),
      messages: _asInt(data['messages'], 'type_breakdown.messages'),
    );
  }
}

class DashboardLatestScan {
  const DashboardLatestScan({
    required this.content,
    required this.riskScore,
    required this.result,
    required this.details,
    required this.scannedAt,
  });

  final String content;
  final int riskScore;
  final String result;
  final String? details;
  final String scannedAt;

  factory DashboardLatestScan.fromJson(Map<String, dynamic> json) {
    return DashboardLatestScan(
      content: _asString(json['content'], 'latest_scan.content'),
      riskScore: _asInt(json['risk_score'], 'latest_scan.risk_score'),
      result: _asString(json['result'], 'latest_scan.result'),
      details: _asNullableString(json['details'], 'latest_scan.details'),
      scannedAt: _asString(json['scanned_at'], 'latest_scan.scanned_at'),
    );
  }
}

class DashboardScan {
  const DashboardScan({
    required this.id,
    required this.content,
    required this.scanType,
    required this.riskScore,
    required this.result,
    required this.scannedAt,
  });

  final int id;
  final String content;
  final String scanType;
  final int riskScore;
  final String result;
  final String scannedAt;

  factory DashboardScan.fromJson(Map<String, dynamic> json) {
    return DashboardScan(
      id: _asInt(json['id'], 'recent_scans.id'),
      content: _asString(json['content'], 'recent_scans.content'),
      scanType: _asString(json['scan_type'], 'recent_scans.scan_type'),
      riskScore: _asInt(json['risk_score'], 'recent_scans.risk_score'),
      result: _asString(json['result'], 'recent_scans.result'),
      scannedAt: _asString(json['scanned_at'], 'recent_scans.scanned_at'),
    );
  }
}

class DashboardHighRiskScan {
  const DashboardHighRiskScan({
    required this.id,
    required this.content,
    required this.scanType,
    required this.result,
    required this.scannedAt,
  });

  final int id;
  final String content;
  final String scanType;
  final String result;
  final String scannedAt;

  factory DashboardHighRiskScan.fromJson(Map<String, dynamic> json) {
    return DashboardHighRiskScan(
      id: _asInt(json['id'], 'recent_high_risk.id'),
      content: _asString(json['content'], 'recent_high_risk.content'),
      scanType: _asString(json['scan_type'], 'recent_high_risk.scan_type'),
      result: _asString(json['result'], 'recent_high_risk.result'),
      scannedAt: _asString(json['scanned_at'], 'recent_high_risk.scanned_at'),
    );
  }
}

class DashboardServiceException implements Exception {
  const DashboardServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

Map<String, dynamic> _asMap(Object? value, String field) {
  if (value is Map<String, dynamic>) return value;
  throw DashboardServiceException(
    'The server returned an invalid $field object.',
  );
}

List<Object?> _asList(Object? value, String field) {
  if (value is List<Object?>) return value;
  throw DashboardServiceException(
    'The server returned an invalid $field list.',
  );
}

int _asInt(Object? value, String field) {
  if (value is int) return value;
  throw DashboardServiceException(
    'The server returned an invalid $field value.',
  );
}

String _asString(Object? value, String field) {
  if (value is String) return value;
  throw DashboardServiceException(
    'The server returned an invalid $field value.',
  );
}

String? _asNullableString(Object? value, String field) {
  if (value == null || value is String) return value as String?;
  throw DashboardServiceException(
    'The server returned an invalid $field value.',
  );
}

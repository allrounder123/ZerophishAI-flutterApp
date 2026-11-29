import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';

class ScanHistoryService {
  const ScanHistoryService({
    required this.apiService,
    required this.authService,
  });

  final ApiService apiService;
  final AuthService authService;

  Future<List<ScanHistoryRecord>> fetchHistory({int limit = 100}) async {
    try {
      final token = await authService.readAccessToken();
      if (token == null || token.trim().isEmpty) {
        throw const ScanHistoryServiceException(
          'Your session has expired. Please log in again.',
          statusCode: 401,
        );
      }

      final response = await apiService.get(
        '/api/scans',
        queryParameters: {'limit': '$limit'},
        bearerToken: token,
      );
      final records = _asList(response);
      return records
          .map(
            (item) =>
                ScanHistoryRecord.fromJson(_asMap(item, 'scan history record')),
          )
          .toList(growable: false);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        var message = error.message;
        try {
          await authService.logout();
        } on AuthServiceException catch (logoutError) {
          message = '$message ${logoutError.message}';
        }
        throw ScanHistoryServiceException(
          message,
          statusCode: error.statusCode,
        );
      }
      throw ScanHistoryServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on AuthServiceException catch (error) {
      throw ScanHistoryServiceException(
        error.message,
        statusCode: error.statusCode,
      );
    } on SocketException {
      throw const ScanHistoryServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const ScanHistoryServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }
}

class ScanHistoryRecord {
  const ScanHistoryRecord({
    required this.id,
    required this.content,
    required this.scanType,
    required this.riskScore,
    required this.result,
    required this.details,
    required this.scannedAt,
  });

  final int id;
  final String content;
  final String scanType;
  final int riskScore;
  final String result;
  final String? details;
  final String scannedAt;

  factory ScanHistoryRecord.fromJson(Map<String, dynamic> json) {
    return ScanHistoryRecord(
      id: _asInt(json['id'], 'id'),
      content: _asString(json['content'], 'content'),
      scanType: _asString(json['scan_type'], 'scan_type'),
      riskScore: _asInt(json['risk_score'], 'risk_score'),
      result: _asString(json['result'], 'result'),
      details: _asNullableString(json['details'], 'details'),
      scannedAt: _asString(json['scanned_at'], 'scanned_at'),
    );
  }
}

class ScanHistoryServiceException implements Exception {
  const ScanHistoryServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

List<Object?> _asList(Object? value) {
  if (value is List<Object?>) return value;
  throw const ScanHistoryServiceException(
    'The server returned an invalid scan history list.',
  );
}

Map<String, dynamic> _asMap(Object? value, String field) {
  if (value is Map<String, dynamic>) return value;
  throw ScanHistoryServiceException(
    'The server returned an invalid $field object.',
  );
}

int _asInt(Object? value, String field) {
  if (value is int) return value;
  throw ScanHistoryServiceException(
    'The server returned an invalid $field value.',
  );
}

String _asString(Object? value, String field) {
  if (value is String) return value;
  throw ScanHistoryServiceException(
    'The server returned an invalid $field value.',
  );
}

String? _asNullableString(Object? value, String field) {
  if (value == null || value is String) return value as String?;
  throw ScanHistoryServiceException(
    'The server returned an invalid $field value.',
  );
}

import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_service.dart';
import 'auth_service.dart';

class ScanService {
  const ScanService({
    required this.apiService,
    required this.authService,
  });

  final ApiService apiService;
  final AuthService authService;

  Future<ScanResult> scan({
    required String content,
    required String scanType,
  }) async {
    try {
      final token = await authService.readAccessToken();
      final response = await apiService.post(
        '/api/scan',
        body: {'content': content, 'scan_type': scanType},
        bearerToken: token,
      );
      return ScanResult.fromJson(response);
    } on ApiException catch (error) {
      throw ScanServiceException(error.message, statusCode: error.statusCode);
    } on AuthServiceException catch (error) {
      throw ScanServiceException(error.message, statusCode: error.statusCode);
    } on SocketException {
      throw const ScanServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const ScanServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }
}

class ScanResult {
  const ScanResult({
    required this.id,
    required this.content,
    required this.scanType,
    required this.riskScore,
    required this.result,
    required this.details,
    required this.scannedAt,
    required this.reasoning,
    required this.heuristicFlags,
    required this.breakdown,
    required this.network,
    required this.engine,
  });

  final int? id;
  final String content;
  final String scanType;
  final int riskScore;
  final String result;
  final String details;
  final String scannedAt;
  final String reasoning;
  final List<String> heuristicFlags;
  final Map<String, int> breakdown;
  final ScanNetworkInfo? network;
  final String engine;

  factory ScanResult.fromJson(Object? json) {
    final data = _asMap(json, 'scan response');
    final networkData = data['network'];

    return ScanResult(
      id: _asNullableInt(data['id'], 'id'),
      content: _asString(data['content'], 'content'),
      scanType: _asString(data['scan_type'], 'scan_type'),
      riskScore: _asInt(data['risk_score'], 'risk_score'),
      result: _asString(data['result'], 'result'),
      details: _asString(data['details'], 'details'),
      scannedAt: _asString(data['scanned_at'], 'scanned_at'),
      reasoning: _asString(data['reasoning'], 'reasoning'),
      heuristicFlags: _asStringList(data['heuristic_flags'], 'heuristic_flags'),
      breakdown: _asIntMap(data['breakdown'], 'breakdown'),
      network: networkData == null
          ? null
          : ScanNetworkInfo.fromJson(_asMap(networkData, 'network')),
      engine: _asString(data['engine'], 'engine'),
    );
  }
}

class ScanNetworkInfo {
  const ScanNetworkInfo({
    required this.url,
    required this.domain,
    required this.ipAddress,
    required this.redirectChain,
    required this.sslStatus,
    required this.domainAgeDays,
    required this.creationDate,
    required this.error,
  });

  final String url;
  final String domain;
  final String? ipAddress;
  final List<ScanRedirect> redirectChain;
  final String sslStatus;
  final int? domainAgeDays;
  final String? creationDate;
  final String? error;

  factory ScanNetworkInfo.fromJson(Map<String, dynamic> json) {
    return ScanNetworkInfo(
      url: _asString(json['url'], 'network.url'),
      domain: _asString(json['domain'], 'network.domain'),
      ipAddress: _asNullableString(json['ip_address'], 'network.ip_address'),
      redirectChain: _asList(json['redirect_chain'], 'network.redirect_chain')
          .map(
            (item) => ScanRedirect.fromJson(
              _asMap(item, 'network redirect'),
            ),
          )
          .toList(growable: false),
      sslStatus: _asString(json['ssl_status'], 'network.ssl_status'),
      domainAgeDays: _asNullableInt(
        json['domain_age_days'],
        'network.domain_age_days',
      ),
      creationDate: _asNullableString(
        json['creation_date'],
        'network.creation_date',
      ),
      error: _asNullableString(json['error'], 'network.error'),
    );
  }
}

class ScanRedirect {
  const ScanRedirect({
    required this.step,
    required this.url,
    required this.statusCode,
    required this.isFinal,
  });

  final int step;
  final String url;
  final Object statusCode;
  final bool? isFinal;

  factory ScanRedirect.fromJson(Map<String, dynamic> json) {
    final statusCode = json['status_code'];
    if (statusCode is! int && statusCode is! String) {
      throw const ScanServiceException(
        'The server returned an invalid network.redirect_chain.status_code.',
      );
    }
    return ScanRedirect(
      step: _asInt(json['step'], 'network.redirect_chain.step'),
      url: _asString(json['url'], 'network.redirect_chain.url'),
      statusCode: statusCode,
      isFinal: _asNullableBool(
        json['is_final'],
        'network.redirect_chain.is_final',
      ),
    );
  }
}

class ScanServiceException implements Exception {
  const ScanServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

Map<String, dynamic> _asMap(Object? value, String field) {
  if (value is Map<String, dynamic>) return value;
  throw ScanServiceException('The server returned an invalid $field object.');
}

List<Object?> _asList(Object? value, String field) {
  if (value is List<Object?>) return value;
  throw ScanServiceException('The server returned an invalid $field list.');
}

int _asInt(Object? value, String field) {
  if (value is int) return value;
  throw ScanServiceException('The server returned an invalid $field value.');
}

int? _asNullableInt(Object? value, String field) {
  if (value == null || value is int) return value as int?;
  throw ScanServiceException('The server returned an invalid $field value.');
}

String _asString(Object? value, String field) {
  if (value is String) return value;
  throw ScanServiceException('The server returned an invalid $field value.');
}

String? _asNullableString(Object? value, String field) {
  if (value == null || value is String) return value as String?;
  throw ScanServiceException('The server returned an invalid $field value.');
}

bool? _asNullableBool(Object? value, String field) {
  if (value == null || value is bool) return value as bool?;
  throw ScanServiceException('The server returned an invalid $field value.');
}

List<String> _asStringList(Object? value, String field) {
  final values = _asList(value, field);
  if (values.every((item) => item is String)) {
    return values.cast<String>().toList(growable: false);
  }
  throw ScanServiceException('The server returned an invalid $field list.');
}

Map<String, int> _asIntMap(Object? value, String field) {
  final data = _asMap(value, field);
  if (data.values.every((item) => item is int)) {
    return data.map((key, item) => MapEntry(key, item as int));
  }
  throw ScanServiceException('The server returned an invalid $field object.');
}

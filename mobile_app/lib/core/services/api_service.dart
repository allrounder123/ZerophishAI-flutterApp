import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';

class ApiService {
  ApiService({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUri = Uri.parse(baseUrl ?? AppConstants.apiBaseUrl);

  final http.Client _client;
  final Uri _baseUri;

  Future<Object?> get(
    String path, {
    String? bearerToken,
    Map<String, String>? queryParameters,
  }) {
    return _send(
      'GET',
      path,
      bearerToken: bearerToken,
      queryParameters: queryParameters,
    );
  }

  Future<Object?> post(
    String path, {
    Object? body,
    String? bearerToken,
    Map<String, String>? queryParameters,
  }) {
    return _send(
      'POST',
      path,
      body: body,
      bearerToken: bearerToken,
      queryParameters: queryParameters,
    );
  }

  Future<Object?> put(
    String path, {
    Object? body,
    String? bearerToken,
    Map<String, String>? queryParameters,
  }) {
    return _send(
      'PUT',
      path,
      body: body,
      bearerToken: bearerToken,
      queryParameters: queryParameters,
    );
  }

  Future<Object?> _send(
    String method,
    String path, {
    Object? body,
    String? bearerToken,
    Map<String, String>? queryParameters,
  }) async {
    final uri = _buildUri(path, queryParameters);
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (bearerToken != null && bearerToken.isNotEmpty)
        'Authorization': 'Bearer $bearerToken',
    };
    final encodedBody = body == null ? null : jsonEncode(body);

    final response = switch (method) {
      'GET' => await _client.get(uri, headers: headers),
      'POST' => await _client.post(uri, headers: headers, body: encodedBody),
      'PUT' => await _client.put(uri, headers: headers, body: encodedBody),
      _ => throw ArgumentError.value(method, 'method', 'Unsupported method'),
    };

    final decodedBody = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw _buildHttpException(response, decodedBody);
    }
    return decodedBody;
  }

  Uri _buildUri(String path, Map<String, String>? queryParameters) {
    final normalizedBasePath = _baseUri.path.endsWith('/')
        ? _baseUri.path
        : '${_baseUri.path}/';
    final normalizedRequestPath = path.startsWith('/')
        ? path.substring(1)
        : path;

    return _baseUri.replace(
      path: '$normalizedBasePath$normalizedRequestPath',
      queryParameters: queryParameters,
    );
  }

  Object? _decodeResponse(http.Response response) {
    if (response.body.isEmpty) return null;

    try {
      return jsonDecode(response.body);
    } on FormatException {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        throw ApiException(
          statusCode: response.statusCode,
          message: 'The server returned an invalid JSON response.',
        );
      }
      return response.body;
    }
  }

  ApiException _buildHttpException(
    http.Response response,
    Object? responseBody,
  ) {
    final statusCode = response.statusCode;
    final serverMessage = _extractMessage(responseBody);

    if (statusCode == 401) {
      return ApiException(
        statusCode: statusCode,
        message: serverMessage ?? 'Authentication is required or has expired.',
      );
    }
    if (statusCode == 429) {
      return ApiException(
        statusCode: statusCode,
        message: serverMessage ?? 'Too many requests. Please try again later.',
        retryAfter: response.headers['retry-after'],
      );
    }

    return ApiException(
      statusCode: statusCode,
      message: serverMessage ?? 'The request failed with status $statusCode.',
    );
  }

  String? _extractMessage(Object? responseBody) {
    if (responseBody is Map<String, dynamic>) {
      final detail = responseBody['detail'];
      final message = responseBody['message'] ?? detail;
      if (message is String && message.isNotEmpty) return message;
    }
    if (responseBody is String && responseBody.isNotEmpty) {
      return responseBody;
    }
    return null;
  }

  void close() {
    _client.close();
  }
}

class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.retryAfter,
  });

  final int statusCode;
  final String message;
  final String? retryAfter;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

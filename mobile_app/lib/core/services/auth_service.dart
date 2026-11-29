import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;

import 'api_service.dart';

typedef OAuthBrowserAuthenticator = Future<String> Function({
  required String url,
  required String callbackUrlScheme,
});

class AuthService {
  AuthService({
    ApiService? apiService,
    FlutterSecureStorage? secureStorage,
    this.oauthAuthenticator,
  }) : _apiService = apiService ?? ApiService(),
       _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const _tokenStorageKey = 'zerophish_access_token';

  final ApiService _apiService;
  final FlutterSecureStorage _secureStorage;
  final OAuthBrowserAuthenticator? oauthAuthenticator;

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final session = await _authenticate(
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    final promptKey = _passwordPromptKey(email);
    try {
      final alreadyPrompted = await _secureStorage.read(key: promptKey);
      if (alreadyPrompted == 'true') return session;
      await _secureStorage.write(key: promptKey, value: 'true');
    } on PlatformException {
      throw const AuthServiceException(
        'Could not securely remember the password-save prompt state.',
      );
    }
    return AuthSession(
      accessToken: session.accessToken,
      user: session.user,
      shouldOfferPasswordSave: true,
    );
  }

  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final session = await _authenticate(
      '/auth/register',
      body: {'full_name': fullName, 'email': email, 'password': password},
      persistSession: false,
    );
    await logout();
    return session;
  }

  String _passwordPromptKey(String email) {
    final normalizedEmail = email.trim().toLowerCase();
    final emailHash = sha256.convert(utf8.encode(normalizedEmail));
    return 'zerophish_password_prompted_$emailHash';
  }

  Future<AuthSession> signInWithProvider(OAuthProvider provider) async {
    final callbackUri = kIsWeb
        ? Uri.base.resolve('auth.html')
        : Uri.parse('zerophish://auth/callback');
    final codeVerifier = _secureRandomToken(32);
    final clientState = _secureRandomToken(32);
    final codeChallenge = base64Url
        .encode(sha256.convert(utf8.encode(codeVerifier)).bytes)
        .replaceAll('=', '');

    try {
      final startResponse = await _apiService.post(
        '/auth/${provider.name}/mobile/start',
        body: {
          'code_challenge': codeChallenge,
          'client_state': clientState,
          'callback_uri': callbackUri.toString(),
        },
      );
      if (startResponse is! Map<String, dynamic> ||
          startResponse['authorization_url'] is! String ||
          startResponse['client_state'] != clientState) {
        throw const AuthServiceException(
          'The server returned an invalid OAuth sign-in request.',
        );
      }

      final authenticate = oauthAuthenticator ?? _authenticateInBrowser;
      final callback = Uri.parse(
        await authenticate(
          url: startResponse['authorization_url'] as String,
          callbackUrlScheme: callbackUri.scheme,
        ),
      );
      if (!_matchesCallback(callback, callbackUri)) {
        throw const AuthServiceException(
          'The OAuth callback did not match this sign-in request.',
        );
      }
      if (!_constantTimeEquals(
        callback.queryParameters['state'] ?? '',
        clientState,
      )) {
        throw const AuthServiceException(
          'The OAuth sign-in state could not be verified. Please try again.',
        );
      }
      final providerError = callback.queryParameters['error'];
      if (providerError != null) {
        throw AuthServiceException(
          providerError == 'access_denied'
              ? '${provider.displayName} sign-in was cancelled.'
              : '${provider.displayName} sign-in was not completed.',
        );
      }
      final code = callback.queryParameters['code'];
      if (code == null || code.isEmpty) {
        throw AuthServiceException(
          '${provider.displayName} did not return a sign-in code.',
        );
      }

      final exchangeResponse = await _apiService.post(
        '/auth/oauth/exchange',
        body: {'code': code, 'code_verifier': codeVerifier},
      );
      final session = AuthSession.fromJson(exchangeResponse);
      try {
        await _secureStorage.write(
          key: _tokenStorageKey,
          value: session.accessToken,
        );
      } on PlatformException {
        throw const AuthServiceException(
          'Secure session storage is unavailable. Please try again.',
        );
      }
      return session;
    } on ApiException catch (error) {
      throw AuthServiceException(error.message, statusCode: error.statusCode);
    } on SocketException {
      throw const AuthServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    } on PlatformException catch (error) {
      final providerError = '${error.code} ${error.message}'.toLowerCase();
      if (providerError.contains('cancel')) {
        throw AuthServiceException(
          '${provider.displayName} sign-in was cancelled.',
        );
      }
      throw AuthServiceException(
        '${provider.displayName} sign-in could not be completed. Check the '
        'OAuth configuration and try again.',
      );
    }
  }

  Future<String> _authenticateInBrowser({
    required String url,
    required String callbackUrlScheme,
  }) {
    return FlutterWebAuth2.authenticate(
      url: url,
      callbackUrlScheme: callbackUrlScheme,
    );
  }

  String _secureRandomToken(int byteLength) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  bool _matchesCallback(Uri actual, Uri expected) =>
      actual.scheme == expected.scheme &&
      actual.host == expected.host &&
      actual.port == expected.port &&
      actual.path == expected.path;

  bool _constantTimeEquals(String first, String second) {
    final firstBytes = utf8.encode(first);
    final secondBytes = utf8.encode(second);
    var difference = firstBytes.length ^ secondBytes.length;
    final comparisonLength = max(firstBytes.length, secondBytes.length);
    for (var index = 0; index < comparisonLength; index++) {
      final firstByte = index < firstBytes.length ? firstBytes[index] : 0;
      final secondByte = index < secondBytes.length ? secondBytes[index] : 0;
      difference |= firstByte ^ secondByte;
    }
    return difference == 0;
  }

  Future<AuthSession> _authenticate(
    String path, {
    required Map<String, String> body,
    bool persistSession = true,
  }) async {
    try {
      final response = await _apiService.post(path, body: body);
      final session = AuthSession.fromJson(response);
      if (persistSession) {
        await _secureStorage.write(
          key: _tokenStorageKey,
          value: session.accessToken,
        );
      }
      return session;
    } on ApiException catch (error) {
      throw AuthServiceException(error.message, statusCode: error.statusCode);
    } on SocketException {
      throw const AuthServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    } on PlatformException {
      throw const AuthServiceException(
        'Secure session storage is unavailable. Please try again.',
      );
    }
  }

  Future<String?> readAccessToken() async {
    try {
      return await _secureStorage.read(key: _tokenStorageKey);
    } on PlatformException {
      throw const AuthServiceException(
        'Could not read the securely stored session.',
      );
    }
  }

  Future<AuthUser?> validateSession() async {
    final token = await readAccessToken();
    if (token == null || token.trim().isEmpty) return null;

    try {
      final response = await _apiService.get('/auth/me', bearerToken: token);
      if (response is! Map<String, dynamic>) {
        throw const AuthServiceException(
          'The server returned an unexpected session response.',
        );
      }
      return AuthUser.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await logout();
        return null;
      }
      throw AuthServiceException(error.message, statusCode: error.statusCode);
    } on SocketException {
      throw const AuthServiceException(
        'Could not reach the ZeroPhish AI server to validate your session.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'Could not connect to the ZeroPhish AI server to validate your '
        'session.',
      );
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await readAccessToken();
    if (token == null || token.trim().isEmpty) {
      throw const AuthServiceException(
        'Your session has expired. Please sign in again.',
        statusCode: 401,
      );
    }

    try {
      await _apiService.post(
        '/auth/change-password',
        body: {
          'current_password': currentPassword,
          'new_password': newPassword,
        },
        bearerToken: token,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 401) await logout();
      throw AuthServiceException(error.message, statusCode: error.statusCode);
    } on SocketException {
      throw const AuthServiceException(
        'Could not reach the ZeroPhish AI server. Check your connection and '
        'configured backend URL.',
      );
    } on http.ClientException {
      throw const AuthServiceException(
        'Could not connect to the ZeroPhish AI server. Check your connection '
        'and configured backend URL.',
      );
    }
  }

  Future<void> logout() async {
    try {
      await _secureStorage.delete(key: _tokenStorageKey);
    } on PlatformException {
      throw const AuthServiceException(
        'Could not clear the securely stored session.',
      );
    }
  }

  void close() {
    _apiService.close();
  }
}

enum OAuthProvider {
  google('Google'),
  github('GitHub');

  const OAuthProvider(this.displayName);

  final String displayName;
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.user,
    this.shouldOfferPasswordSave = false,
  });

  final String accessToken;
  final AuthUser user;
  final bool shouldOfferPasswordSave;

  factory AuthSession.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const AuthServiceException(
        'The server returned an unexpected authentication response.',
      );
    }

    final accessToken = json['access_token'];
    final userData = json['user'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw const AuthServiceException(
        'The server response did not include an access token.',
      );
    }
    if (userData is! Map<String, dynamic>) {
      throw const AuthServiceException(
        'The server response did not include user details.',
      );
    }

    return AuthSession(
      accessToken: accessToken,
      user: AuthUser.fromJson(userData),
    );
  }
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.subscriptionPlan,
  });

  final int id;
  final String email;
  final String fullName;
  final String subscriptionPlan;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final email = json['email'];
    final fullName = json['full_name'];
    final subscriptionPlan = json['subscription_plan'];
    if (id is! int ||
        email is! String ||
        fullName is! String ||
        subscriptionPlan is! String ||
        email.isEmpty ||
        fullName.isEmpty ||
        subscriptionPlan.isEmpty) {
      throw const AuthServiceException(
        'The server returned incomplete user details.',
      );
    }

    return AuthUser(
      id: id,
      email: email,
      fullName: fullName,
      subscriptionPlan: subscriptionPlan,
    );
  }
}

class AuthServiceException implements Exception {
  const AuthServiceException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

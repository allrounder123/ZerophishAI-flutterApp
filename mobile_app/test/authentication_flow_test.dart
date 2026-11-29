import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/features/auth/login_screen.dart';
import 'package:zerophish_mobile/features/auth/registration_screen.dart';

void main() {
  for (final provider in OAuthProvider.values) {
    test(
      '${provider.displayName} OAuth uses PKCE and stores the JWT',
      () async {
        FlutterSecureStorage.setMockInitialValues({});
        String? clientState;
        String? codeChallenge;
        final apiClient = MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (request.url.path == '/auth/${provider.name}/mobile/start') {
            clientState = body['client_state'] as String;
            codeChallenge = body['code_challenge'] as String;
            return http.Response(
              jsonEncode({
                'authorization_url': 'https://provider.example/oauth',
                'client_state': clientState,
              }),
              200,
            );
          }

          expect(request.url.path, '/auth/oauth/exchange');
          expect(body['code'], 'single-use-code');
          final verifier = body['code_verifier'] as String;
          final challenge = base64Url
              .encode(sha256.convert(utf8.encode(verifier)).bytes)
              .replaceAll('=', '');
          expect(challenge, codeChallenge);
          return http.Response(
            jsonEncode({
              'access_token': 'test-jwt-token',
              'user': {
                'id': 42,
                'email': 'oauth@example.test',
                'full_name': 'OAuth User',
                'subscription_plan': 'Free',
              },
            }),
            200,
          );
        });
        final authService = AuthService(
          apiService: ApiService(
            client: apiClient,
            baseUrl: 'https://api.example.test',
          ),
          oauthAuthenticator:
              ({required String url, required String callbackUrlScheme}) async {
                expect(url, 'https://provider.example/oauth');
                expect(callbackUrlScheme, 'zerophish');
                return Uri(
                  scheme: 'zerophish',
                  host: 'auth',
                  path: '/callback',
                  queryParameters: {
                    'code': 'single-use-code',
                    'state': clientState ?? '',
                  },
                ).toString();
              },
        );
        addTearDown(authService.close);

        final session = await authService.signInWithProvider(provider);

        expect(session.user.email, 'oauth@example.test');
        expect(
          await const FlutterSecureStorage().read(
            key: 'zerophish_access_token',
          ),
          'test-jwt-token',
        );
      },
    );
  }

  testWidgets('login email autofill and Enter submit use backend auth', (
    tester,
  ) async {
    final authService = _RecordingAuthService();
    addTearDown(authService.close);

    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(authService: authService)),
    );

    expect(find.byType(AutofillGroup), findsOneWidget);
    final emailField = tester.widget<EditableText>(
      find.byType(EditableText).first,
    );
    expect(emailField.autofillHints, contains(AutofillHints.email));
    expect(emailField.autofillHints, contains(AutofillHints.username));

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'person@example.com');
    await tester.enterText(fields.at(1), 'password123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(authService.loginCalls, 1);
    expect(
      find.text('Login request reached the auth service.'),
      findsOneWidget,
    );
  });

  testWidgets('registration Enter submits after validation', (tester) async {
    final authService = _RecordingAuthService();
    addTearDown(authService.close);

    await tester.pumpWidget(
      MaterialApp(home: RegistrationScreen(authService: authService)),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test User');
    await tester.enterText(fields.at(1), 'person@example.com');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'password123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(authService.registrationCalls, 1);
    expect(
      find.text('Registration request reached the auth service.'),
      findsOneWidget,
    );
  });

  testWidgets('social login shows loading and reports backend errors', (
    tester,
  ) async {
    final authService = _RecordingAuthService();
    final signIn = Completer<AuthSession>();
    authService.socialSignIn = (_) => signIn.future;
    addTearDown(authService.close);

    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(authService: authService)),
    );
    final githubButton = find.text('Continue with GitHub');
    await tester.ensureVisible(githubButton);
    await tester.tap(githubButton);
    await tester.pump();

    expect(authService.providers, [OAuthProvider.github]);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    signIn.completeError(
      const AuthServiceException('GitHub credentials are not configured.'),
    );
    await tester.pumpAndSettle();

    expect(find.text('GitHub credentials are not configured.'), findsOneWidget);
  });
}

class _RecordingAuthService extends AuthService {
  _RecordingAuthService()
    : super(
        apiService: ApiService(
          client: MockClient((_) async => http.Response('{}', 200)),
        ),
      );

  int loginCalls = 0;
  int registrationCalls = 0;
  final List<OAuthProvider> providers = [];
  Future<AuthSession> Function(OAuthProvider provider)? socialSignIn;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    throw const AuthServiceException('Login request reached the auth service.');
  }

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registrationCalls++;
    throw const AuthServiceException(
      'Registration request reached the auth service.',
    );
  }

  @override
  Future<AuthSession> signInWithProvider(OAuthProvider provider) {
    providers.add(provider);
    return socialSignIn?.call(provider) ??
        Future<AuthSession>.error(
          AuthServiceException('${provider.displayName} login failed.'),
        );
  }
}

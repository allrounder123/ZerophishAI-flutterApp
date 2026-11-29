import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:zerophish_mobile/core/services/api_service.dart';
import 'package:zerophish_mobile/core/services/auth_service.dart';
import 'package:zerophish_mobile/core/navigation/app_routes.dart';
import 'package:zerophish_mobile/features/auth/auth_startup_gate.dart';
import 'package:zerophish_mobile/features/auth/login_screen.dart';
import 'package:zerophish_mobile/features/auth/registration_screen.dart';

void main() {
  testWidgets('dashboard route redirects only when session is invalid', (
    tester,
  ) async {
    final authService = _GateAuthService();

    await tester.pumpWidget(
      MaterialApp(
        home: AuthStartupGate(
          routeName: AppRoutes.dashboard,
          authService: authService,
        ),
        routes: {
          AppRoutes.login: (_) =>
              const Scaffold(body: Text('Login destination')),
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(authService.validationCalls, 1);
    expect(find.text('Login destination'), findsOneWidget);
  });

  testWidgets('session validation network error does not redirect to login', (
    tester,
  ) async {
    final authService = _GateAuthService()
      ..validationError = const AuthServiceException(
        'Could not reach the server.',
      );

    await tester.pumpWidget(
      MaterialApp(
        home: AuthStartupGate(
          routeName: AppRoutes.dashboard,
          authService: authService,
        ),
        routes: {
          AppRoutes.login: (_) =>
              const Scaffold(body: Text('Login destination')),
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(authService.validationCalls, 1);
    expect(find.text('Could not verify your session'), findsOneWidget);
    expect(find.text('Login destination'), findsNothing);
  });

  test('only the first successful login requests a password save', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final authService = AuthService(
      apiService: ApiService(
        client: MockClient(
          (_) async => http.Response(jsonEncode(_authResponse), 200),
        ),
        baseUrl: 'https://api.example.test',
      ),
    );
    addTearDown(authService.close);

    final firstLogin = await authService.login(
      email: 'Person@example.test',
      password: 'password123',
    );
    final nextLogin = await authService.login(
      email: 'person@example.test',
      password: 'password123',
    );

    expect(firstLogin.shouldOfferPasswordSave, isTrue);
    expect(nextLogin.shouldOfferPasswordSave, isFalse);
  });

  test('registration does not keep a session token', () async {
    FlutterSecureStorage.setMockInitialValues({
      'zerophish_access_token': 'previous-token',
    });
    final authService = AuthService(
      apiService: ApiService(
        client: MockClient(
          (_) async => http.Response(jsonEncode(_authResponse), 200),
        ),
        baseUrl: 'https://api.example.test',
      ),
    );
    addTearDown(authService.close);

    await authService.register(
      fullName: 'Test User',
      email: 'person@example.test',
      password: 'password123',
    );

    expect(
      await const FlutterSecureStorage().read(key: 'zerophish_access_token'),
      isNull,
    );
  });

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

    final autofillGroup = tester.widget<AutofillGroup>(
      find.byType(AutofillGroup),
    );
    expect(autofillGroup.onDisposeAction, AutofillContextAction.cancel);
    final autofillFields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .toList();
    expect(autofillFields.first.autofillHints, [AutofillHints.username]);
    expect(autofillFields.last.autofillHints, [AutofillHints.password]);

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

    final autofillGroup = tester.widget<AutofillGroup>(
      find.byType(AutofillGroup),
    );
    expect(autofillGroup.onDisposeAction, AutofillContextAction.cancel);
    final autofillFields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .toList();
    expect(autofillFields[1].autofillHints, [AutofillHints.email]);
    expect(autofillFields[2].autofillHints, [AutofillHints.newPassword]);
    expect(autofillFields[3].autofillHints, [AutofillHints.newPassword]);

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

  testWidgets('successful login commits autofill only when requested', (
    tester,
  ) async {
    final authService = _RecordingAuthService()
      ..loginResult = const AuthSession(
        accessToken: 'test-token',
        user: _testUser,
        shouldOfferPasswordSave: true,
      );
    addTearDown(authService.close);

    final finishCalls = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      (call) async {
        if (call.method == 'TextInput.finishAutofillContext') {
          finishCalls.add(call.arguments as bool);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(authService: authService),
        routes: {
          '/dashboard': (_) => const Scaffold(body: Text('Dashboard route')),
        },
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'person@example.test');
    await tester.enterText(fields.at(1), 'password123');
    final submit = find.text('Log in').first;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(finishCalls, [true]);
    expect(find.text('Dashboard route'), findsOneWidget);
  });

  testWidgets('successful registration returns to login without saving', (
    tester,
  ) async {
    final authService = _RecordingAuthService()
      ..registrationResult = const AuthSession(
        accessToken: 'registration-token',
        user: _testUser,
      );
    addTearDown(authService.close);

    final finishCalls = <bool>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.textInput,
      (call) async {
        if (call.method == 'TextInput.finishAutofillContext') {
          finishCalls.add(call.arguments as bool);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.textInput,
        null,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: RegistrationScreen(
          returnToLoginOnBack: true,
          authService: authService,
        ),
        routes: {
          '/login': (_) => const Scaffold(body: Text('Login destination')),
        },
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test User');
    await tester.enterText(fields.at(1), 'person@example.test');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'password123');
    final submit = find.text('Create account').first;
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(finishCalls, [false]);
    expect(find.text('Login destination'), findsOneWidget);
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

const _testUser = AuthUser(
  id: 1,
  email: 'person@example.test',
  fullName: 'Test User',
  subscriptionPlan: 'Free',
);

const _authResponse = {
  'access_token': 'test-token',
  'user': {
    'id': 1,
    'email': 'person@example.test',
    'full_name': 'Test User',
    'subscription_plan': 'Free',
  },
};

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
  AuthSession? loginResult;
  AuthSession? registrationResult;

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    if (loginResult != null) return loginResult!;
    throw const AuthServiceException('Login request reached the auth service.');
  }

  @override
  Future<AuthSession> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    registrationCalls++;
    if (registrationResult != null) return registrationResult!;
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

class _GateAuthService extends _RecordingAuthService {
  int validationCalls = 0;
  AuthServiceException? validationError;

  @override
  Future<AuthUser?> validateSession() async {
    validationCalls++;
    final error = validationError;
    if (error != null) throw error;
    return null;
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import 'auth_validators.dart';
import 'registration_screen.dart';
import 'widgets/auth_page_layout.dart';
import 'widgets/auth_submit_button.dart';
import 'widgets/auth_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.authService});

  final AuthService? authService;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isSubmitting = false;
  OAuthProvider? _loadingSocialProvider;

  @override
  void dispose() {
    if (widget.authService == null) _authService.close();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final session = await _authService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      TextInput.finishAutofillContext(shouldSave: true);
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => DashboardScreen(user: session.user),
        ),
        (_) => false,
      );
    } on AuthServiceException catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _signInWithProvider(OAuthProvider provider) async {
    if (_isSubmitting || _loadingSocialProvider != null) return;
    setState(() => _loadingSocialProvider = provider);
    try {
      final session = await _authService.signInWithProvider(provider);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => DashboardScreen(user: session.user),
        ),
        (_) => false,
      );
    } on AuthServiceException catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    } finally {
      if (mounted) setState(() => _loadingSocialProvider = null);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFB42318) : null,
        ),
      );
  }

  Future<void> _openRegistration() {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RegistrationScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AuthPageLayout(
      title: 'Welcome back',
      subtitle: 'Sign in to your account',
      isRegistration: false,
      onGoogleSignIn: () => _signInWithProvider(OAuthProvider.google),
      onGitHubSignIn: () => _signInWithProvider(OAuthProvider.github),
      isBusy: _isSubmitting || _loadingSocialProvider != null,
      loadingSocialProvider: _loadingSocialProvider,
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthTextField(
              label: 'Email address',
              hint: 'you@example.com',
              controller: _emailController,
              validator: AuthValidators.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [
                AutofillHints.username,
                AutofillHints.email,
              ],
              prefixIcon: Icons.email_outlined,
            ),
            const SizedBox(height: 18),
            AuthTextField(
              label: 'Password',
              hint: 'Enter your password',
              controller: _passwordController,
              validator: AuthValidators.password,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submitForm(),
              autofillHints: const [AutofillHints.password],
              obscureText: !_isPasswordVisible,
              prefixIcon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                tooltip: _isPasswordVisible ? 'Hide password' : 'Show password',
                onPressed: _isSubmitting
                    ? null
                    : () {
                        setState(() {
                          _isPasswordVisible = !_isPasswordVisible;
                        });
                      },
                icon: Icon(
                  _isPasswordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
            const SizedBox(height: 24),
            AuthSubmitButton(
              label: 'Log in',
              onPressed: _submitForm,
              isLoading: _isSubmitting,
            ),
          ],
        ),
      ),
      footer: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            "Don't have an account?",
            style: textTheme.bodyMedium?.copyWith(color: AppColors.navyBlue),
          ),
          TextButton(
            onPressed: _isSubmitting ? null : _openRegistration,
            child: const Text('Create account'),
          ),
        ],
      ),
    );
  }
}

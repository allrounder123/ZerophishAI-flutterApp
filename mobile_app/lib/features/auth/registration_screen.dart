import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import 'auth_validators.dart';
import 'login_screen.dart';
import 'widgets/auth_page_layout.dart';
import 'widgets/auth_submit_button.dart';
import 'widgets/auth_text_field.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({
    super.key,
    this.returnToLoginOnBack = false,
    this.authService,
  });

  final bool returnToLoginOnBack;
  final AuthService? authService;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  late final AuthService _authService = widget.authService ?? AuthService();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isPasswordVisible = false;
  bool _isConfirmPasswordVisible = false;
  bool _isSubmitting = false;
  OAuthProvider? _loadingSocialProvider;

  @override
  void dispose() {
    if (widget.authService == null) _authService.close();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      final session = await _authService.register(
        fullName: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;

      TextInput.finishAutofillContext(shouldSave: true);
      Navigator.of(context).pushAndRemoveUntil<void>(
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
      Navigator.of(context).pushAndRemoveUntil<void>(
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

  void _openLogin() {
    if (widget.returnToLoginOnBack) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AuthPageLayout(
      title: 'Create your account',
      subtitle: 'Join ZeroPhish and stay safe online.',
      isRegistration: true,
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
              label: 'Full name',
              hint: 'Your name',
              controller: _nameController,
              validator: AuthValidators.name,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              prefixIcon: Icons.person_outline_rounded,
            ),
            const SizedBox(height: 16),
            AuthTextField(
              label: 'Email address',
              hint: 'you@example.com',
              controller: _emailController,
              validator: AuthValidators.email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              prefixIcon: Icons.email_outlined,
            ),
            const SizedBox(height: 16),
            AuthTextField(
              label: 'Password',
              hint: 'Create a password',
              controller: _passwordController,
              validator: AuthValidators.password,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              obscureText: !_isPasswordVisible,
              prefixIcon: Icons.lock_outline_rounded,
              helperText: 'Minimum 8 characters',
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
            const SizedBox(height: 16),
            AuthTextField(
              label: 'Confirm password',
              hint: 'Re-enter your password',
              controller: _confirmPasswordController,
              validator: (value) => AuthValidators.confirmPassword(
                value,
                _passwordController.text,
              ),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submitForm(),
              autofillHints: const [AutofillHints.newPassword],
              obscureText: !_isConfirmPasswordVisible,
              prefixIcon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                tooltip: _isConfirmPasswordVisible
                    ? 'Hide password'
                    : 'Show password',
                onPressed: _isSubmitting
                    ? null
                    : () {
                        setState(() {
                          _isConfirmPasswordVisible =
                              !_isConfirmPasswordVisible;
                        });
                      },
                icon: Icon(
                  _isConfirmPasswordVisible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
            ),
            const SizedBox(height: 24),
            AuthSubmitButton(
              label: 'Create account',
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
            'Already have an account?',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.navyBlue),
          ),
          TextButton(
            onPressed: _isSubmitting ? null : _openLogin,
            child: const Text('Log in'),
          ),
        ],
      ),
    );
  }
}

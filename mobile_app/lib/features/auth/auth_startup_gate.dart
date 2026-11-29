import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import 'login_screen.dart';

class AuthStartupGate extends StatefulWidget {
  const AuthStartupGate({super.key});

  @override
  State<AuthStartupGate> createState() => _AuthStartupGateState();
}

class _AuthStartupGateState extends State<AuthStartupGate> {
  final _authService = AuthService();
  AuthUser? _user;
  String? _error;
  bool _isLoading = true;
  bool _continueToLogin = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restoreSession());
  }

  @override
  void dispose() {
    _authService.close();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _continueToLogin = false;
    });

    try {
      final user = await _authService.validateSession();
      if (!mounted) return;
      setState(() {
        _user = user;
        _isLoading = false;
      });
    } on AuthServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.electricBlue),
        ),
      );
    }

    if (_error != null && !_continueToLogin) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.cloud_off_rounded,
                      color: AppColors.electricBlue,
                      size: 44,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Could not verify your session',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.navyBlue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: const Color(0xFF64748B)),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _restoreSession,
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _continueToLogin = true),
                      child: const Text('Continue to login'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (_user != null) return DashboardScreen(user: _user);
    return const LoginScreen();
  }
}

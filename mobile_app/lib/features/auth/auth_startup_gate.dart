import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/dashboard_screen.dart';
import '../email_scanner/email_scanner_screen.dart';
import '../history/history_screen.dart';
import '../plans/upgrade_plan_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../threat_intelligence/threat_intelligence_screen.dart';
import '../url_scanner/url_scanner_screen.dart';

class AuthStartupGate extends StatefulWidget {
  const AuthStartupGate({
    required this.routeName,
    this.initialUser,
    this.authService,
    super.key,
  });

  final String routeName;
  final AuthUser? initialUser;
  final AuthService? authService;

  @override
  State<AuthStartupGate> createState() => _AuthStartupGateState();
}

class _AuthStartupGateState extends State<AuthStartupGate> {
  AuthService? _authService;
  AuthService get _sessionService =>
      _authService ??= widget.authService ?? AuthService();
  AuthUser? _user;
  String? _error;
  bool _isLoading = false;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _user = widget.initialUser;
    if (_user == null) {
      _isLoading = true;
      unawaited(_restoreSession());
    }
  }

  @override
  void dispose() {
    if (widget.authService == null) _authService?.close();
    super.dispose();
  }

  Future<void> _restoreSession() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final user = await _sessionService.validateSession();
      if (!mounted) return;
      setState(() {
        _user = user;
        _isLoading = false;
      });
      if (user == null) _scheduleLoginRedirect();
    } on AuthServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _isLoading = false;
      });
    }
  }

  void _scheduleLoginRedirect() {
    if (_redirectScheduled) return;
    _redirectScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil<void>(
        AppRoutes.login,
        (route) => route.settings.name == AppRoutes.home,
      );
    });
  }

  void _continueToLogin() {
    Navigator.of(context).pushNamedAndRemoveUntil<void>(
      AppRoutes.login,
      (route) => route.settings.name == AppRoutes.home,
    );
  }

  void _navigateToSection(AuthUser user, String section) {
    if (section == 'Help Center') {
      unawaited(_openHelpCenter());
      return;
    }

    final routeName = AppRoutes.dashboardRouteForSection(section);
    if (routeName == null) return;

    final navigator = Navigator.of(context);
    if (routeName == AppRoutes.dashboard) {
      var foundDashboard = false;
      navigator.popUntil((route) {
        if (route.settings.name == AppRoutes.dashboard) {
          foundDashboard = true;
          return true;
        }
        return route.isFirst;
      });
      if (!foundDashboard) {
        navigator.pushReplacementNamed(AppRoutes.dashboard, arguments: user);
      }
      return;
    }

    navigator.pushNamed<void>(routeName, arguments: user);
  }

  Future<void> _openHelpCenter() async {
    final baseUri = Uri.parse(AppConstants.apiBaseUrl);
    final basePath = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';
    final uri = baseUri.replace(path: '${basePath}info/faq');

    bool launched;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(error.message ?? 'Could not open the Help Center.'),
          ),
        );
      return;
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Could not open the Help Center.')),
        );
    }
  }

  Widget _buildAuthenticatedPage(AuthUser user) {
    void onNavigate(String section) => _navigateToSection(user, section);

    switch (widget.routeName) {
      case AppRoutes.emailScan:
        return EmailScannerScreen(onNavigate: onNavigate);
      case AppRoutes.urlScanner:
        return UrlScannerScreen(
          onOpenEmailScan: () => onNavigate('Email Scan'),
          onNavigate: onNavigate,
        );
      case AppRoutes.scanHistory:
        return HistoryScreen(onNavigate: onNavigate);
      case AppRoutes.threatIntelligence:
        return ThreatIntelligenceScreen(onNavigate: onNavigate);
      case AppRoutes.reports:
        return ReportsScreen(onNavigate: onNavigate);
      case AppRoutes.settings:
        return SettingsScreen(onNavigate: onNavigate);
      case AppRoutes.upgradePlan:
        return const UpgradePlanScreen();
      case AppRoutes.dashboard:
      default:
        return DashboardScreen(user: user, onNavigate: onNavigate);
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

    if (_error != null) {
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
                      onPressed: () => unawaited(_restoreSession()),
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: _continueToLogin,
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

    final user = _user;
    if (user != null) return _buildAuthenticatedPage(user);
    _scheduleLoginRedirect();
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(color: AppColors.electricBlue),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/scan_service.dart';
import '../../core/theme/app_colors.dart';
import '../auth/login_screen.dart';
import '../auth/registration_screen.dart';
import '../dashboard/dashboard_screen.dart';

const _landingPurple = Color(0xFF635BFF);
const _landingPurpleHover = Color(0xFF524BE0);
Color get _landingBackground => AppColors.pageBackground;
Color get _landingText => AppColors.navyBlue;
Color get _landingMuted => AppColors.muted;
const _landingLightMuted = Color(0xFF9CA3AF);
Color get _landingBorder => AppColors.border;
const _landingDarkPanel = Color(0xFF12141D);
const _landingRisk = Color(0xFFEF4444);
const _landingSafe = Color(0xFF10B981);

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final _authService = AuthService();
  final _apiService = ApiService();
  final _scanController = TextEditingController();
  final _scrollController = ScrollController();
  final _isScrolled = ValueNotifier<bool>(false);
  final _featuresKey = GlobalKey();
  final _howItWorksKey = GlobalKey();
  final _trustedByKey = GlobalKey();
  late final ScanService _scanService = ScanService(
    apiService: _apiService,
    authService: _authService,
  );
  late final Future<void> _sessionCheck;

  bool _isCheckingSavedSession = true;
  bool _hasSavedSession = false;
  bool _isContinuing = false;
  bool _isScanning = false;
  bool _scanRequiresSignIn = false;
  ScanResult? _scanResult;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateHeaderElevation);
    _sessionCheck = _checkSavedSession();
    unawaited(_sessionCheck);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_updateHeaderElevation)
      ..dispose();
    _isScrolled.dispose();
    _scanController.dispose();
    _authService.close();
    _apiService.close();
    super.dispose();
  }

  void _updateHeaderElevation() {
    if (!_scrollController.hasClients) return;
    final isScrolled = _scrollController.offset > 40;
    if (_isScrolled.value != isScrolled) {
      _isScrolled.value = isScrolled;
    }
  }

  Future<void> _checkSavedSession() async {
    try {
      final token = await _authService.readAccessToken();
      if (!mounted) return;
      setState(() {
        _hasSavedSession = token != null && token.trim().isNotEmpty;
        _isCheckingSavedSession = false;
      });
    } on AuthServiceException catch (error) {
      if (!mounted) return;
      setState(() => _isCheckingSavedSession = false);
      _showMessage(error.message, isError: true);
    }
  }

  Future<void> _continueToDashboard() async {
    if (_isContinuing) return;
    setState(() => _isContinuing = true);
    try {
      final user = await _authService.validateSession();
      if (!mounted) return;
      if (user == null) {
        setState(() => _hasSavedSession = false);
        _showMessage('Your session has expired. Please sign in again.');
        return;
      }
      Navigator.of(context).pushAndRemoveUntil<void>(
        MaterialPageRoute<void>(builder: (_) => DashboardScreen(user: user)),
        (_) => false,
      );
    } on AuthServiceException catch (error) {
      if (mounted) _showMessage(error.message, isError: true);
    } finally {
      if (mounted) setState(() => _isContinuing = false);
    }
  }

  Future<void> _openDashboard() async {
    if (_isCheckingSavedSession) await _sessionCheck;
    if (!mounted) return;
    if (_hasSavedSession) {
      await _continueToDashboard();
    } else {
      _openLogin(context);
    }
  }

  Future<void> _scanFromLanding() async {
    final content = _scanController.text.trim();
    if (content.isEmpty) {
      setState(() {
        _scanError = 'Enter a link or email to scan.';
        _scanResult = null;
        _scanRequiresSignIn = false;
      });
      return;
    }
    if (_isScanning) return;

    setState(() {
      _isScanning = true;
      _scanError = null;
      _scanResult = null;
      _scanRequiresSignIn = false;
    });

    try {
      final result = await _scanService.scan(
        content: content,
        scanType: _detectScanType(content),
      );
      if (!mounted) return;
      setState(() => _scanResult = result);
      _scanController.clear();
    } on ScanServiceException catch (error) {
      if (!mounted) return;
      setState(() {
        _scanError = error.message;
        _scanRequiresSignIn = error.statusCode == 401;
      });
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  String _detectScanType(String content) {
    if (RegExp(r'^(https?://|www\.)', caseSensitive: false).hasMatch(content)) {
      return 'URL';
    }
    final emailParts = content.split('@');
    if (emailParts.length > 1 &&
        RegExp(
          r'\.[a-z]{2,}$',
          caseSensitive: false,
        ).hasMatch(emailParts.last.trim())) {
      return 'Email';
    }
    return 'Message';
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

  void _openLogin(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const LoginScreen()));
  }

  void _openRegistration(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const RegistrationScreen(returnToLoginOnBack: true),
      ),
    );
  }

  void _scrollTo(GlobalKey sectionKey) {
    final sectionContext = sectionKey.currentContext;
    if (sectionContext == null) return;
    unawaited(
      Scrollable.ensureVisible(
        sectionContext,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeInOutCubic,
        alignment: 0.02,
      ),
    );
  }

  void _handleMenuAction(_LandingMenuAction action) {
    switch (action) {
      case _LandingMenuAction.features:
        _scrollTo(_featuresKey);
        break;
      case _LandingMenuAction.howItWorks:
        _scrollTo(_howItWorksKey);
        break;
      case _LandingMenuAction.trustedBy:
        _scrollTo(_trustedByKey);
        break;
      case _LandingMenuAction.dashboard:
        unawaited(_openDashboard());
        break;
      case _LandingMenuAction.signIn:
        _openLogin(context);
        break;
      case _LandingMenuAction.getStarted:
        _openRegistration(context);
        break;
    }
  }

  Future<void> _openInfoPage(String pageId, String label) async {
    final baseUri = Uri.parse(AppConstants.apiBaseUrl);
    final basePath = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';
    final uri = baseUri.replace(path: '${basePath}info/$pageId');
    await _openUri(uri, label);
  }

  Future<void> _openUri(Uri uri, String label) async {
    bool launched;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
    } on PlatformException catch (error) {
      _showMessage(error.message ?? 'Could not open $label.', isError: true);
      return;
    }
    if (!launched && mounted) {
      _showMessage('Could not open $label.', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final headerHeight = width >= 900 ? 76.0 : 68.0;
    final baseTheme = Theme.of(context);

    return Theme(
      data: baseTheme.copyWith(
        textTheme: baseTheme.textTheme.apply(fontFamily: 'Inter'),
      ),
      child: Scaffold(
        backgroundColor: _landingBackground,
        body: Stack(
          children: [
            const Positioned(
              top: -270,
              right: -210,
              child: _LandingGlow(size: 670, opacity: 0.15),
            ),
            const Positioned(
              top: 230,
              left: -250,
              child: _LandingGlow(size: 510, opacity: 0.08),
            ),
            SafeArea(
              child: CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverPersistentHeader(
                    pinned: true,
                    delegate: _LandingHeaderDelegate(
                      height: headerHeight,
                      child: _buildHeader(context, width),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        _buildHero(context, width),
                        _buildFeaturesSection(width),
                        _buildHowItWorksSection(width),
                        _buildTrustedBySection(width),
                        _buildFooter(width),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, double width) {
    final showFullNavigation = width >= 1024;
    final showHeaderActions = width >= 560;

    return ValueListenableBuilder<bool>(
      valueListenable: _isScrolled,
      builder: (context, isScrolled, _) {
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            color: _landingBackground.withValues(
              alpha: isScrolled ? 0.97 : 0.90,
            ),
            boxShadow: isScrolled
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.07),
                      blurRadius: 16,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    const _BrandLogo(),
                    if (showFullNavigation) ...[
                      const SizedBox(width: 48),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _HeaderLink(
                              label: 'Features',
                              onTap: () => _scrollTo(_featuresKey),
                            ),
                            _HeaderLink(
                              label: 'How It Works',
                              onTap: () => _scrollTo(_howItWorksKey),
                            ),
                            _HeaderLink(
                              label: 'Trusted By',
                              onTap: () => _scrollTo(_trustedByKey),
                            ),
                            _HeaderLink(
                              label: 'Dashboard',
                              onTap: () => unawaited(_openDashboard()),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 34),
                      _buildHeaderActions(),
                    ] else ...[
                      const Spacer(),
                      if (showHeaderActions) ...[
                        TextButton(
                          onPressed: () => _openLogin(context),
                          style: TextButton.styleFrom(
                            foregroundColor: _landingText,
                            textStyle: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          child: const Text('Sign In'),
                        ),
                        const SizedBox(width: 8),
                        _GetStartedButton(
                          compact: true,
                          onPressed: () => _openRegistration(context),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _buildMenuButton(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderActions() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          onPressed: () => _openLogin(context),
          style: TextButton.styleFrom(
            foregroundColor: _landingText,
            textStyle: const TextStyle(fontWeight: FontWeight.w600),
          ),
          child: const Text('Sign In'),
        ),
        const SizedBox(width: 12),
        _GetStartedButton(onPressed: () => _openRegistration(context)),
      ],
    );
  }

  Widget _buildMenuButton() {
    return PopupMenuButton<_LandingMenuAction>(
      tooltip: 'Open navigation menu',
      icon: Icon(Icons.menu_rounded, color: _landingText),
      onSelected: _handleMenuAction,
      itemBuilder: (context) => const [
        PopupMenuItem(
          value: _LandingMenuAction.features,
          child: Text('Features'),
        ),
        PopupMenuItem(
          value: _LandingMenuAction.howItWorks,
          child: Text('How It Works'),
        ),
        PopupMenuItem(
          value: _LandingMenuAction.trustedBy,
          child: Text('Trusted By'),
        ),
        PopupMenuItem(
          value: _LandingMenuAction.dashboard,
          child: Text('Dashboard'),
        ),
        PopupMenuDivider(),
        PopupMenuItem(value: _LandingMenuAction.signIn, child: Text('Sign In')),
        PopupMenuItem(
          value: _LandingMenuAction.getStarted,
          child: Text('Get Started Free'),
        ),
      ],
    );
  }

  Widget _buildHero(BuildContext context, double width) {
    final isDesktop = width >= 960;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            isDesktop ? 70 : 42,
            24,
            isDesktop ? 60 : 38,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 6,
                      child: _buildHeroCopy(
                        context,
                        constraints.maxWidth * 0.53,
                        centered: false,
                      ),
                    ),
                    const SizedBox(width: 36),
                    Expanded(flex: 5, child: _buildHeroGraphic(compact: false)),
                  ],
                );
              }

              return Column(
                children: [
                  _buildHeroCopy(context, constraints.maxWidth, centered: true),
                  const SizedBox(height: 32),
                  _buildHeroGraphic(compact: true),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCopy(
    BuildContext context,
    double width, {
    required bool centered,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final headingSize = width >= 540
        ? 54.0
        : width < 360
        ? 32.0
        : 39.0;
    final alignment = centered ? TextAlign.center : TextAlign.left;
    final headingStyle = textTheme.headlineLarge?.copyWith(
      color: _landingText,
      fontSize: headingSize,
      fontWeight: FontWeight.w800,
      letterSpacing: -1.8,
      height: 1.08,
    );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) {
        return Opacity(
          opacity: progress,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - progress)),
            child: child,
          ),
        );
      },
      child: Column(
        crossAxisAlignment: centered
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFEAE8FF),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              'Phishing Protection, Built for Everyone',
              style: textTheme.labelMedium?.copyWith(
                color: _landingPurple,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Stay one step ahead\nof '),
                TextSpan(
                  text: 'phishing attacks.',
                  style: headingStyle?.copyWith(color: _landingPurple),
                ),
              ],
            ),
            textAlign: alignment,
            style: headingStyle,
          ),
          const SizedBox(height: 24),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text(
              'ZeroPhish AI detects suspicious links, scams, and harmful '
              'websites in seconds so you can browse, click, and connect '
              'with confidence.',
              textAlign: alignment,
              style: textTheme.bodyLarge?.copyWith(
                color: _landingMuted,
                fontSize: 17,
                height: 1.65,
              ),
            ),
          ),
          const SizedBox(height: 30),
          _buildLandingScanBox(),
          if (_scanResult != null || _scanError != null) ...[
            const SizedBox(height: 14),
            _buildInlineScanResult(context),
          ],
          const SizedBox(height: 20),
          Wrap(
            alignment: centered ? WrapAlignment.center : WrapAlignment.start,
            spacing: 12,
            runSpacing: 12,
            children: [
              _GetStartedButton(
                onPressed: () => _openRegistration(context),
                label: 'Get Started for Free',
                icon: Icons.arrow_forward_rounded,
              ),
              OutlinedButton(
                onPressed: () => _openLogin(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _landingText,
                  side: BorderSide(color: _landingBorder),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: const Text('Sign In'),
              ),
              if (_isCheckingSavedSession)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _landingPurple,
                  ),
                )
              else if (_hasSavedSession)
                TextButton.icon(
                  onPressed: _isContinuing
                      ? null
                      : () => unawaited(_continueToDashboard()),
                  icon: _isContinuing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.dashboard_outlined, size: 18),
                  label: Text(
                    _isContinuing ? 'Checking session...' : 'Continue',
                  ),
                  style: TextButton.styleFrom(foregroundColor: _landingPurple),
                ),
            ],
          ),
          const SizedBox(height: 34),
          _buildTrustMetrics(context, centered: centered),
        ],
      ),
    );
  }

  Widget _buildLandingScanBox() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 510;
        final input = TextField(
          controller: _scanController,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => unawaited(_scanFromLanding()),
          decoration: InputDecoration(
            hintText: 'Paste a link or email to scan...',
            hintStyle: const TextStyle(color: _landingLightMuted),
            prefixIcon: const Icon(Icons.link_rounded, color: _landingPurple),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
          ),
        );
        final scanButton = FilledButton(
          onPressed: _isScanning ? null : () => unawaited(_scanFromLanding()),
          style: FilledButton.styleFrom(
            backgroundColor: _landingPurple,
            disabledBackgroundColor: _landingPurple.withValues(alpha: 0.65),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_isScanning ? 'Scanning...' : 'Scan Now'),
              const SizedBox(width: 8),
              if (_isScanning)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              else
                const Icon(Icons.arrow_forward_rounded, size: 18),
            ],
          ),
        );

        return Container(
          constraints: const BoxConstraints(maxWidth: 570),
          padding: EdgeInsets.all(compact ? 12 : 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _landingBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.045),
                blurRadius: 20,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [input, scanButton],
                )
              : Row(
                  children: [
                    Expanded(child: input),
                    const SizedBox(width: 8),
                    scanButton,
                  ],
                ),
        );
      },
    );
  }

  Widget _buildInlineScanResult(BuildContext context) {
    final result = _scanResult;
    final isError = result == null;
    final statusColor = isError
        ? _landingRisk
        : result.result.toLowerCase().contains('safe')
        ? _landingSafe
        : result.result.toLowerCase().contains('suspicious')
        ? const Color(0xFFD97706)
        : _landingRisk;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.07),
        border: Border.all(color: statusColor.withValues(alpha: 0.24)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.shield_outlined,
            color: statusColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result?.result ??
                      (_scanRequiresSignIn
                          ? 'Sign in required'
                          : 'Scan failed'),
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  result?.details ?? _scanError ?? '',
                  style: TextStyle(color: _landingMuted, height: 1.4),
                ),
                if (_scanRequiresSignIn)
                  TextButton(
                    onPressed: () => _openLogin(context),
                    style: TextButton.styleFrom(
                      foregroundColor: _landingPurple,
                      padding: const EdgeInsets.only(top: 6),
                    ),
                    child: const Text('Sign In'),
                  ),
              ],
            ),
          ),
          if (result != null)
            Text(
              '${result.riskScore}/100',
              style: TextStyle(color: statusColor, fontWeight: FontWeight.w800),
            ),
        ],
      ),
    );
  }

  Widget _buildTrustMetrics(BuildContext context, {required bool centered}) {
    const metrics = [
      _LandingMetric(
        icon: Icons.verified_user_outlined,
        value: '50+',
        label: 'Threat Sources',
      ),
      _LandingMetric(
        icon: Icons.schedule_rounded,
        value: '< 2s',
        label: 'Analysis Speed',
      ),
      _LandingMetric(
        icon: Icons.all_inbox_outlined,
        value: 'Live',
        label: 'Neural Audit',
      ),
    ];

    return Wrap(
      alignment: centered ? WrapAlignment.center : WrapAlignment.start,
      spacing: 24,
      runSpacing: 14,
      children: metrics
          .map(
            (metric) => SizedBox(
              width: 142,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFEAE8FF),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(metric.icon, color: _landingPurple, size: 21),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          metric.value,
                          style: TextStyle(
                            color: _landingText,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          metric.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: _landingMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildHeroGraphic({required bool compact}) {
    return SizedBox(
      height: compact ? 500 : 530,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 410),
              child: const _ScanResultPreview(),
            ),
          ),
          if (!compact) ...[
            const Positioned(
              left: 0,
              top: 68,
              child: _FloatingIcon(
                icon: Icons.link_rounded,
                shape: BoxShape.circle,
              ),
            ),
            const Positioned(
              right: 0,
              top: 190,
              child: _FloatingIcon(icon: Icons.shield_rounded),
            ),
            const Positioned(
              right: -4,
              bottom: 82,
              child: _FloatingIcon(
                icon: Icons.mail_outline_rounded,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFeaturesSection(double width) {
    const features = [
      _LandingFeature(
        icon: Icons.schedule_rounded,
        title: 'Real-time Protection',
        description: 'Checks links and emails instantly against our threat intelligence.',
      ),
      _LandingFeature(
        icon: Icons.psychology_outlined,
        title: 'Neural Threat Analysis',
        description: 'Advanced neural networks identify even the newest phishing techniques without manual intervention.',
      ),
      _LandingFeature(
        icon: Icons.bolt_rounded,
        title: 'Instant Results',
        description: 'Get a clear risk score and detailed analysis in seconds.',
      ),
      _LandingFeature(
        icon: Icons.lock_outline_rounded,
        title: 'Your Privacy First',
        description: "We don't store your data. Ever.",
      ),
    ];

    return Container(
      key: _featuresKey,
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: width < 600 ? 20 : 32,
        vertical: width < 600 ? 32 : 46,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1000
                  ? 4
                  : constraints.maxWidth >= 620
                  ? 2
                  : 1;
              final panelPadding = width < 600 ? 24.0 : 40.0;
              final contentWidth = constraints.maxWidth - panelPadding * 2;
              final itemWidth = (contentWidth - ((columns - 1) * 24)) / columns;

              return Container(
                padding: EdgeInsets.all(panelPadding),
                decoration: BoxDecoration(
                  color: _landingDarkPanel,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: _landingDarkPanel.withValues(alpha: 0.12),
                      blurRadius: 28,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Wrap(
                  spacing: 24,
                  runSpacing: 28,
                  children: features
                      .map(
                        (feature) => SizedBox(
                          width: itemWidth,
                          child: _FeatureItem(feature: feature),
                        ),
                      )
                      .toList(),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHowItWorksSection(double width) {
    const steps = [
      _LandingStep(
        number: '1',
        icon: Icons.link_rounded,
        title: 'Submit',
        description: 'Paste a link or email you want to check.',
      ),
      _LandingStep(
        number: '2',
        icon: Icons.search_rounded,
        title: 'Scan',
        description: 'Our system analyzes it using multiple engines.',
      ),
      _LandingStep(
        number: '3',
        icon: Icons.verified_user_outlined,
        title: 'Stay Safe',
        description: 'Get the result and decide with confidence.',
      ),
    ];

    return Container(
      key: _howItWorksKey,
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: width < 600 ? 24 : 32,
        vertical: width < 600 ? 48 : 68,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 1020) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(width: 250, child: _HowItWorksIntro()),
                    const SizedBox(width: 46),
                    Expanded(
                      child: Row(
                        children: [
                          for (
                            var index = 0;
                            index < steps.length;
                            index++
                          ) ...[
                            Expanded(child: _StepCard(step: steps[index])),
                            if (index < steps.length - 1)
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 18),
                                child: Icon(
                                  Icons.arrow_forward_rounded,
                                  color: _landingLightMuted,
                                  size: 20,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              }

              final horizontalSteps = constraints.maxWidth >= 700;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _HowItWorksIntro(),
                  const SizedBox(height: 36),
                  if (horizontalSteps)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: steps
                          .map(
                            (step) => Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                ),
                                child: _StepCard(step: step),
                              ),
                            ),
                          )
                          .toList(),
                    )
                  else
                    Column(
                      children: [
                        for (var index = 0; index < steps.length; index++) ...[
                          _StepCard(step: steps[index]),
                          if (index < steps.length - 1)
                            const SizedBox(height: 22),
                        ],
                      ],
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTrustedBySection(double width) {
    return Container(
      key: _trustedByKey,
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        width < 600 ? 24 : 32,
        width < 600 ? 20 : 18,
        width < 600 ? 24 : 32,
        width < 600 ? 48 : 76,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final logos = const [
                _TrustedBrand(name: 'Google', icon: Icons.g_mobiledata_rounded),
                _TrustedBrand(name: 'Microsoft', icon: Icons.window_rounded),
                _TrustedBrand(name: 'NETFLIX', icon: null, netflix: true),
                _TrustedBrand(name: 'airbnb', icon: Icons.apartment_rounded),
                _TrustedBrand(name: 'PayPal', icon: Icons.payments_outlined),
                _TrustedBrand(
                  name: 'shopify',
                  icon: Icons.shopping_bag_outlined,
                ),
              ];
              final logoContent = Wrap(
                alignment: constraints.maxWidth >= 900
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.center,
                spacing: 28,
                runSpacing: 24,
                children: logos.map(_trustedLogo).toList(),
              );

              if (constraints.maxWidth >= 900) {
                return Row(
                  children: [
                    SizedBox(
                      width: 250,
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: 'Trusted by Individuals\n',
                              style: TextStyle(
                                color: _landingText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(text: 'and Teams Worldwide'),
                          ],
                        ),
                        style: TextStyle(color: _landingMuted, height: 1.6),
                      ),
                    ),
                    const SizedBox(width: 46),
                    Expanded(child: logoContent),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Trusted by Individuals\n',
                          style: TextStyle(
                            color: _landingText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(text: 'and Teams Worldwide'),
                      ],
                    ),
                    style: TextStyle(color: _landingMuted, height: 1.6),
                  ),
                  const SizedBox(height: 26),
                  logoContent,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _trustedLogo(_TrustedBrand brand) {
    if (brand.netflix) {
      return Text(
        brand.name,
        style: const TextStyle(
          color: Color(0xFFE50914),
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: -1,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(brand.icon, size: 23, color: _landingLightMuted),
        const SizedBox(width: 5),
        Text(
          brand.name,
          style: const TextStyle(
            color: _landingLightMuted,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildFooter(double width) {
    const columns = [
      _FooterColumn(
        title: 'Company',
        links: [
          _FooterLinkData(label: 'About Us', pageId: 'about'),
          _FooterLinkData(label: 'Contact', pageId: 'contact'),
          _FooterLinkData(label: 'Careers', pageId: 'careers'),
        ],
      ),
      _FooterColumn(
        title: 'Legal',
        links: [
          _FooterLinkData(label: 'Privacy Policy', pageId: 'privacy'),
          _FooterLinkData(label: 'Terms of Service', pageId: 'terms'),
          _FooterLinkData(label: 'Cookie Policy', pageId: 'cookies'),
        ],
      ),
      _FooterColumn(
        title: 'Support',
        links: [
          _FooterLinkData(label: 'Help Center', pageId: 'contact'),
          _FooterLinkData(label: 'FAQ', pageId: 'faq'),
          _FooterLinkData(label: 'Documentation', pageId: 'docs'),
        ],
      ),
    ];

    return Container(
      width: double.infinity,
      color: _landingDarkPanel,
      padding: EdgeInsets.fromLTRB(
        width < 600 ? 24 : 32,
        width < 600 ? 44 : 68,
        width < 600 ? 24 : 32,
        24,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 980;
                  final brand = _buildFooterBrand();
                  final connect = _buildConnectColumn();
                  final footerColumns = [
                    ...columns.map(_buildFooterColumn),
                    connect,
                  ];

                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 275, child: brand),
                        const SizedBox(width: 42),
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: footerColumns,
                          ),
                        ),
                      ],
                    );
                  }

                  final columnWidth = constraints.maxWidth < 520
                      ? constraints.maxWidth
                      : (constraints.maxWidth - 28) / 2;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      brand,
                      const SizedBox(height: 36),
                      Wrap(
                        spacing: 28,
                        runSpacing: 34,
                        children: footerColumns
                            .map(
                              (column) =>
                                  SizedBox(width: columnWidth, child: column),
                            )
                            .toList(),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 54),
              const Divider(color: Color(0xFF363945), height: 1),
              const SizedBox(height: 22),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '\u00a9 2026 ZeroPhish AI. All rights reserved.',
                  style: TextStyle(color: Color(0xFFD1D5DB), fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFooterBrand() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _BrandLogo(isFooter: true),
        const SizedBox(height: 18),
        const Text(
          'Stay one step ahead of phishing attacks. Browse, click, and connect '
          'with absolute confidence.',
          style: TextStyle(
            color: Color(0xFFD1D5DB),
            fontSize: 14,
            height: 1.65,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            _FooterSocialButton(
              icon: Icons.code_rounded,
              label: 'GitHub',
              onPressed: () => unawaited(
                _openUri(Uri.parse('https://github.com'), 'GitHub'),
              ),
            ),
            const SizedBox(width: 12),
            _FooterSocialButton(
              icon: Icons.business_rounded,
              label: 'LinkedIn',
              onPressed: () => unawaited(
                _openUri(Uri.parse('https://linkedin.com'), 'LinkedIn'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFooterColumn(_FooterColumn column) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          column.title.toUpperCase(),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 18),
        for (final link in column.links)
          _FooterTextLink(
            label: link.label,
            onPressed: () => unawaited(_openInfoPage(link.pageId, link.label)),
          ),
      ],
    );
  }

  Widget _buildConnectColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CONNECT',
          style: TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 18),
        _FooterConnectLink(
          icon: Icons.code_rounded,
          label: 'GitHub',
          onPressed: () =>
              unawaited(_openUri(Uri.parse('https://github.com'), 'GitHub')),
        ),
        _FooterConnectLink(
          icon: Icons.business_rounded,
          label: 'LinkedIn',
          onPressed: () => unawaited(
            _openUri(Uri.parse('https://linkedin.com'), 'LinkedIn'),
          ),
        ),
        _FooterConnectLink(
          icon: Icons.mail_outline_rounded,
          label: 'Email Support',
          onPressed: () => unawaited(
            _openUri(
              Uri(scheme: 'mailto', path: 'support@zerophish.com'),
              'Email Support',
            ),
          ),
        ),
      ],
    );
  }
}

class _LandingHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _LandingHeaderDelegate({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(height: height, child: child);
  }

  @override
  bool shouldRebuild(covariant _LandingHeaderDelegate oldDelegate) {
    return height != oldDelegate.height || child != oldDelegate.child;
  }
}

class _LandingGlow extends StatelessWidget {
  const _LandingGlow({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              _landingPurple.withValues(alpha: opacity),
              _landingPurple.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandLogo extends StatelessWidget {
  const _BrandLogo({this.isFooter = false});

  final bool isFooter;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isFooter ? const Color(0xFF34345F) : _landingPurple,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(
            Icons.shield_rounded,
            size: 20,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          AppConstants.appName,
          style: TextStyle(
            color: isFooter ? Colors.white : _landingText,
            fontSize: 19,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}

class _HeaderLink extends StatefulWidget {
  const _HeaderLink({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_HeaderLink> createState() => _HeaderLinkState();
}

class _HeaderLinkState extends State<_HeaderLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: TextButton(
        onPressed: widget.onTap,
        style: TextButton.styleFrom(
          foregroundColor: _hovered ? _landingPurple : _landingText,
          textStyle: const TextStyle(fontWeight: FontWeight.w500),
        ),
        child: Text(widget.label),
      ),
    );
  }
}

class _GetStartedButton extends StatefulWidget {
  const _GetStartedButton({
    required this.onPressed,
    this.compact = false,
    this.label = 'Get Started Free',
    this.icon,
  });

  final VoidCallback onPressed;
  final bool compact;
  final String label;
  final IconData? icon;

  @override
  State<_GetStartedButton> createState() => _GetStartedButtonState();
}

class _GetStartedButtonState extends State<_GetStartedButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: FilledButton(
        onPressed: widget.onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: _hovered ? _landingPurpleHover : _landingPurple,
          foregroundColor: Colors.white,
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 17 : 24,
            vertical: widget.compact ? 12 : 16,
          ),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.label),
            if (widget.icon != null) ...[
              const SizedBox(width: 8),
              Icon(widget.icon, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScanResultPreview extends StatelessWidget {
  const _ScanResultPreview();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _landingBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_rounded, color: _landingSafe, size: 19),
              const SizedBox(width: 8),
              Text(
                'Scan Result',
                style: textTheme.bodyMedium?.copyWith(
                  color: _landingMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    const SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: 0.85,
                        strokeWidth: 6,
                        backgroundColor: Color(0xFFF2F2F4),
                        valueColor: AlwaysStoppedAnimation<Color>(_landingRisk),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '85',
                          style: textTheme.headlineSmall?.copyWith(
                            color: _landingText,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        Text(
                          '/100',
                          style: textTheme.bodySmall?.copyWith(
                            color: _landingLightMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'High Risk',
                      style: textTheme.titleLarge?.copyWith(
                        color: _landingRisk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'This link is potentially dangerous.',
                      style: textTheme.bodySmall?.copyWith(
                        color: _landingMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _RiskTag(
                icon: Icons.gpp_bad_outlined,
                label: 'Phishing',
                color: Color(0xFFDC2626),
                background: Color(0xFFFEE2E2),
              ),
              _RiskTag(
                icon: Icons.bug_report_outlined,
                label: 'Malicious',
                color: Color(0xFFDC2626),
                background: Color(0xFFFEE2E2),
              ),
              _RiskTag(
                icon: Icons.warning_amber_rounded,
                label: 'Suspicious',
                color: Color(0xFFD97706),
                background: Color(0xFFFEF3C7),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: _landingBorder),
          const _AnalysisRow(
            icon: Icons.language_rounded,
            label: 'Domain Information',
            value: 'View details',
            color: Color(0xFF8B5CF6),
          ),
          const _AnalysisRow(
            icon: Icons.sync_alt_rounded,
            label: 'Redirect Analysis',
            value: '2 redirects detected',
            color: Color(0xFF3B82F6),
          ),
          const _AnalysisRow(
            icon: Icons.lock_outline_rounded,
            label: 'SSL Certificate',
            value: 'Invalid certificate',
            valueColor: _landingRisk,
            color: Color(0xFFF59E0B),
          ),
          const _AnalysisRow(
            icon: Icons.shield_outlined,
            label: 'Website Reputation',
            value: 'Poor reputation score',
            color: _landingSafe,
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Scanned 5 seconds ago',
              style: textTheme.labelSmall?.copyWith(color: _landingLightMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskTag extends StatelessWidget {
  const _RiskTag({
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _AnalysisRow extends StatelessWidget {
  const _AnalysisRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 15),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: _landingText,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor ?? _landingMuted,
                fontSize: 11,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: _landingMuted,
          ),
        ],
      ),
    );
  }
}

class _FloatingIcon extends StatelessWidget {
  const _FloatingIcon({required this.icon, this.shape = BoxShape.rectangle});

  final IconData icon;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.surface,
        shape: shape,
        borderRadius: shape == BoxShape.rectangle
            ? BorderRadius.circular(12)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.09),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Icon(icon, color: _landingPurple, size: 21),
    );
  }
}

class _FeatureItem extends StatelessWidget {
  const _FeatureItem({required this.feature});

  final _LandingFeature feature;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(feature.icon, color: _landingPurple, size: 23),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                feature.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                feature.description,
                style: const TextStyle(
                  color: Color(0xFF9CA3AF),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HowItWorksIntro extends StatelessWidget {
  const _HowItWorksIntro();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'How It Works',
          style: TextStyle(
            color: _landingText,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 16),
        Container(width: 40, height: 3, color: _landingPurple),
        const SizedBox(height: 18),
        Text(
          'Three simple steps to a safer online experience.',
          style: TextStyle(color: _landingMuted, fontSize: 15, height: 1.6),
        ),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.step});

  final _LandingStep step;

  @override
  Widget build(BuildContext context) {
    return _HoverLift(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 190),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _landingBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.025),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAE8FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(step.icon, color: _landingPurple, size: 23),
                ),
                const SizedBox(height: 18),
                Text(
                  step.title,
                  style: TextStyle(
                    color: _landingText,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  step.description,
                  style: TextStyle(
                    color: _landingMuted,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: -12,
            top: -12,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: _landingPurple,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: _landingPurple.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Text(
                step.number,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.child});

  final Widget child;

  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hovered ? -4 : 0, 0),
        child: widget.child,
      ),
    );
  }
}

class _FooterTextLink extends StatefulWidget {
  const _FooterTextLink({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  State<_FooterTextLink> createState() => _FooterTextLinkState();
}

class _FooterTextLinkState extends State<_FooterTextLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: TextButton(
        onPressed: widget.onPressed,
        style: TextButton.styleFrom(
          foregroundColor: _hovered ? Colors.white : const Color(0xFFD1D5DB),
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.centerLeft,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 14),
        ),
        child: Text(widget.label),
      ),
    );
  }
}

class _FooterSocialButton extends StatelessWidget {
  const _FooterSocialButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 17),
        color: const Color(0xFFD1D5DB),
        style: IconButton.styleFrom(
          side: const BorderSide(color: Color(0xFF454956)),
          shape: const CircleBorder(),
        ),
      ),
    );
  }
}

class _FooterConnectLink extends StatefulWidget {
  const _FooterConnectLink({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_FooterConnectLink> createState() => _FooterConnectLinkState();
}

class _FooterConnectLinkState extends State<_FooterConnectLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onPressed,
        borderRadius: BorderRadius.circular(4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 15, color: _landingPurple),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: TextStyle(
                  color: _hovered ? Colors.white : const Color(0xFFD1D5DB),
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LandingMetric {
  const _LandingMetric({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;
}

class _LandingFeature {
  const _LandingFeature({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

class _LandingStep {
  const _LandingStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.description,
  });

  final String number;
  final IconData icon;
  final String title;
  final String description;
}

class _TrustedBrand {
  const _TrustedBrand({
    required this.name,
    required this.icon,
    this.netflix = false,
  });

  final String name;
  final IconData? icon;
  final bool netflix;
}

class _FooterColumn {
  const _FooterColumn({required this.title, required this.links});

  final String title;
  final List<_FooterLinkData> links;
}

class _FooterLinkData {
  const _FooterLinkData({required this.label, required this.pageId});

  final String label;
  final String pageId;
}

enum _LandingMenuAction {
  features,
  howItWorks,
  trustedBy,
  dashboard,
  signIn,
  getStarted,
}

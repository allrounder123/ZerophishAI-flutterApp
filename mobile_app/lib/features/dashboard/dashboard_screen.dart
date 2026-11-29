import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/navigation/app_route_observer.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_preferences_service.dart';
import '../../core/services/subscription_service.dart';
import '../../core/theme/app_colors.dart';
import '../../widgets/mobile_app_navigation.dart';
import '../../widgets/account_menu_button.dart';
import '../email_scanner/email_scanner_screen.dart';
import '../history/history_screen.dart';
import '../plans/upgrade_plan_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../threat_intelligence/threat_intelligence_screen.dart';
import '../url_scanner/url_scanner_screen.dart';
import 'dashboard_service.dart';
import 'widgets/dashboard_sidebar.dart';
import 'widgets/dashboard_page_heading.dart';

Color get _dashboardBackground => AppColors.pageBackground;
const _dashboardAccent = Color(0xFF635BFF);
Color get _dashboardBorder => AppColors.border;
Color get _dashboardMuted => AppColors.muted;
const _dashboardGreen = Color(0xFF10B981);
const _dashboardRed = Color(0xFFEF4444);
const _dashboardAmber = Color(0xFFF59E0B);
const _dashboardOrange = Color(0xFFF97316);
const _recentContentFlex = 5;
const _recentColumnFlex = 2;

String _scanTypeLabel(String scanType) {
  switch (scanType.toLowerCase()) {
    case 'url':
      return 'URL';
    case 'email':
      return 'Email';
    case 'message':
    case 'messages':
      return 'Message';
    default:
      return scanType;
  }
}

Color _resultColor(String result) {
  final normalized = result.toLowerCase();
  if (normalized.contains('safe')) return _dashboardGreen;
  if (normalized.contains('high') || normalized.contains('phish')) {
    return _dashboardRed;
  }
  if (normalized.contains('medium')) return _dashboardOrange;
  if (normalized.contains('low')) return _dashboardAmber;
  return _dashboardMuted;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    this.user,
    this.dashboardService,
    this.subscriptionService,
    this.notificationPreferencesService,
    this.onNavigate,
    super.key,
  });

  final AuthUser? user;
  final DashboardService? dashboardService;
  final SubscriptionService? subscriptionService;
  final NotificationPreferencesService? notificationPreferencesService;
  final ValueChanged<String>? onNavigate;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with RouteAware {
  late final ApiService? _apiService = widget.dashboardService == null
      ? ApiService()
      : null;
  late final AuthService? _authService = _apiService == null
      ? null
      : AuthService(apiService: _apiService);
  late final DashboardService _dashboardService =
      widget.dashboardService ??
      DashboardService(apiService: _apiService!, authService: _authService!);
  late final ApiService? _notificationApiService =
      widget.notificationPreferencesService == null ? ApiService() : null;
  late final AuthService? _notificationAuthService =
      _notificationApiService == null
      ? null
      : AuthService(apiService: _notificationApiService);
  late final NotificationPreferencesService _notificationPreferencesService =
      widget.notificationPreferencesService ??
      NotificationPreferencesService(
        apiService: _notificationApiService!,
        authService: _notificationAuthService!,
      );

  DashboardStats? _stats;
  String? _error;
  bool _isLoading = true;
  ModalRoute<dynamic>? _observedRoute;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDashboard());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null && route != _observedRoute) {
      if (_observedRoute != null) appRouteObserver.unsubscribe(this);
      _observedRoute = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    unawaited(_loadDashboard());
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _authService?.close();
    _notificationAuthService?.close();
    super.dispose();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final stats = await _dashboardService.fetchStats();
      if (mounted) setState(() => _stats = stats);
    } on DashboardServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
        return;
      }
      setState(() => _error = error.message);
    } on AuthServiceException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showPlaceholder(BuildContext context, String feature) {
    if (feature == 'Dashboard') return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature is a placeholder for now.')),
      );
  }

  Future<void> _showNotifications(BuildContext context) async {
    late final NotificationPreferences preferences;
    try {
      preferences = await _notificationPreferencesService.fetch();
    } on NotificationPreferencesServiceException catch (error) {
      if (!context.mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
      } else {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    }
    if (!context.mounted) return;

    showDialog<void>(
      context: context,
      builder: (_) => _SecurityAlertsDialog(
        scans: _stats?.recentHighRisk ?? const [],
        alertsEnabled: preferences.securityAlertsEnabled,
        isLoading: _isLoading && _stats == null,
        error: _error,
        onRetry: () {
          Navigator.of(context).pop();
          unawaited(_loadDashboard());
        },
        onViewAll: () {
          Navigator.of(context).pop();
          _handleNavigation(context, 'Scan History');
        },
      ),
    );
  }

  Future<void> _openHelpCenter(BuildContext context) async {
    await _openWebsitePage(context, 'info/faq', 'Help Center');
  }

  Future<void> _openExtensionGuide(BuildContext context) async {
    await _openWebsitePage(context, 'install-extension', 'extension guide');
  }

  Future<void> _openWebsitePage(
    BuildContext context,
    String pagePath,
    String pageName,
  ) async {
    final baseUri = Uri.parse(AppConstants.apiBaseUrl);
    final basePath = baseUri.path.endsWith('/')
        ? baseUri.path
        : '${baseUri.path}/';
    final uri = baseUri.replace(path: '$basePath$pagePath');

    bool launched;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
    } on PlatformException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(error.message ?? 'Could not open the $pageName.'),
          ),
        );
      return;
    }

    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Could not open the $pageName.')),
        );
    }
  }

  void _handleNavigation(BuildContext context, String feature) {
    if (feature == 'Help Center') {
      unawaited(_openHelpCenter(context));
      return;
    }

    final onNavigate = widget.onNavigate;
    if (onNavigate != null) {
      onNavigate(feature);
      return;
    }

    final dashboardRoute = ModalRoute.of(context);
    if (feature == 'Dashboard') {
      if (dashboardRoute != null) {
        Navigator.of(context).popUntil((route) => route == dashboardRoute);
      }
      return;
    }
    if (feature == 'Upgrade Plan') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => UpgradePlanScreen(
            subscriptionService: widget.subscriptionService,
          ),
        ),
      );
      return;
    }
    if (feature == 'Email Scan') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => EmailScannerScreen(
            onOpenDashboard: () {
              if (dashboardRoute != null) {
                Navigator.of(context)
                    .popUntil((route) => route == dashboardRoute);
              }
            },
          ),
        ),
      );
      return;
    }
    if (feature == 'URL Scanner') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => UrlScannerScreen(
            onOpenDashboard: () {
              if (dashboardRoute != null) {
                Navigator.of(context)
                    .popUntil((route) => route == dashboardRoute);
              }
            },
            onOpenEmailScan: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => EmailScannerScreen(
                  onOpenDashboard: () {
                    if (dashboardRoute != null) {
                      Navigator.of(context)
                          .popUntil((route) => route == dashboardRoute);
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }
    if (feature == 'Scan History') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HistoryScreen(
            onNavigate: (section) {
              if (section == 'Dashboard' && dashboardRoute != null) {
                Navigator.of(context)
                    .popUntil((route) => route == dashboardRoute);
              } else {
                _handleNavigation(context, section);
              }
            },
          ),
        ),
      );
      return;
    }
    if (feature == 'Threat Intelligence') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ThreatIntelligenceScreen(
            onNavigate: (section) => _handleNavigation(context, section),
          ),
        ),
      );
      return;
    }
    if (feature == 'Reports') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReportsScreen(
            onNavigate: (section) => _handleNavigation(context, section),
          ),
        ),
      );
      return;
    }
    if (feature == 'Settings') {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(
            onNavigate: (section) => _handleNavigation(context, section),
          ),
        ),
      );
      return;
    }
    _showPlaceholder(context, feature);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return _buildWideDashboard(context);
        }
        return _buildMobileDashboard(context);
      },
    );
  }

  Widget _buildWideDashboard(BuildContext context) {
    return Scaffold(
      backgroundColor: _dashboardBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'Dashboard',
              onSelected: (section) => _handleNavigation(context, section),
              subscriptionService: widget.subscriptionService,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _DesktopDashboardHeader(
                  userName: widget.user?.fullName,
                  onOpenSettings: () => _handleNavigation(context, 'Settings'),
                  onOpenNotifications: () => _showNotifications(context),
                ),
                Expanded(
                  child: _DashboardContent(
                    isWide: true,
                    userName: widget.user?.fullName,
                    stats: _stats,
                    isLoading: _isLoading,
                    error: _error,
                    onRefresh: _loadDashboard,
                    onNavigate: (section) =>
                        _handleNavigation(context, section),
                    onOpenExtensionGuide: () =>
                        unawaited(_openExtensionGuide(context)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileDashboard(BuildContext context) {
    return Scaffold(
      backgroundColor: _dashboardBackground,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navyBlue,
        elevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Open navigation menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu_rounded),
          ),
        ),
        title: const DashboardBrand(compact: true),
        titleSpacing: 0,
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _showNotifications(context),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          AccountMenuButton(
            onOpenSettings: () => _handleNavigation(context, 'Settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: DashboardSidebar(
            isDrawer: true,
            selectedSection: 'Dashboard',
            onSelected: (section) => _handleNavigation(context, section),
            subscriptionService: widget.subscriptionService,
          ),
        ),
      ),
      body: _DashboardContent(
        isWide: false,
        userName: widget.user?.fullName,
        stats: _stats,
        isLoading: _isLoading,
        error: _error,
        onRefresh: _loadDashboard,
        onNavigate: (section) => _handleNavigation(context, section),
        onOpenExtensionGuide: () =>
            unawaited(_openExtensionGuide(context)),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'Dashboard',
        onSelected: (section) => _handleNavigation(context, section),
      ),
    );
  }
}

class _DesktopDashboardHeader extends StatelessWidget {
  const _DesktopDashboardHeader({
    required this.userName,
    required this.onOpenSettings,
    required this.onOpenNotifications,
  });

  final String? userName;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenNotifications;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: _dashboardBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: DashboardPageHeading(
              title: 'Welcome back, ${userName ?? 'there'}',
              subtitle:
                  "Here's what's happening with your security scans today.",
            ),
          ),
          IconButton(
            tooltip: 'Notifications',
            onPressed: onOpenNotifications,
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          const SizedBox(width: 8),
          AccountMenuButton(onOpenSettings: onOpenSettings),
        ],
      ),
    );
  }
}

class _SecurityAlertsDialog extends StatelessWidget {
  const _SecurityAlertsDialog({
    required this.scans,
    required this.alertsEnabled,
    required this.isLoading,
    required this.error,
    required this.onRetry,
    required this.onViewAll,
  });

  final List<DashboardHighRiskScan> scans;
  final bool alertsEnabled;
  final bool isLoading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final width = math.min(MediaQuery.sizeOf(context).width * 0.9, 440.0);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.notifications_active_outlined),
          const SizedBox(width: 10),
          Expanded(child: Text('Security alerts', style: textTheme.titleLarge)),
        ],
      ),
      content: SizedBox(
        width: width,
        height: 350,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              alertsEnabled
                  ? 'Alerts from your saved high-risk scan records.'
                  : 'Security alerts are disabled. Re-enable them in Settings.',
              style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
            ),
            const SizedBox(height: 12),
            if (!alertsEnabled)
              Expanded(
                child: Center(
                  child: Text(
                    'High-risk scan alerts are turned off for this account.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: _dashboardMuted,
                    ),
                  ),
                ),
              )
            else if (isLoading && scans.isEmpty)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (error != null && scans.isEmpty)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      error!,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              )
            else if (scans.isEmpty)
              Expanded(
                child: Center(
                  child: Text(
                    'No high-risk scans are recorded in your recent activity.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: _dashboardMuted,
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: scans.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, color: _dashboardBorder),
                  itemBuilder: (context, index) {
                    final scan = scans[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.warning_amber_rounded,
                        color: _dashboardRed,
                      ),
                      title: Text(
                        scan.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${_scanTypeLabel(scan.scanType)} · ${scan.result} · '
                        '${scan.scannedAt}',
                      ),
                      onTap: onViewAll,
                    );
                  },
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          onPressed: onViewAll,
          child: const Text('View scan history'),
        ),
      ],
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.isWide,
    required this.userName,
    required this.stats,
    required this.isLoading,
    required this.error,
    required this.onRefresh,
    required this.onNavigate,
    required this.onOpenExtensionGuide,
  });

  final bool isWide;
  final String? userName;
  final DashboardStats? stats;
  final bool isLoading;
  final String? error;
  final Future<void> Function() onRefresh;
  final ValueChanged<String> onNavigate;
  final VoidCallback onOpenExtensionGuide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasRightRail = isWide && constraints.maxWidth >= 1050;
        return RefreshIndicator(
          onRefresh: onRefresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(isWide ? 22 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isWide) ...[
                  _MobileWelcomeHeader(userName: userName),
                  const SizedBox(height: 20),
                ],
                if (error != null && stats != null)
                  _DashboardErrorBanner(message: error!, onRetry: onRefresh),
                if (isLoading && stats != null)
                  const LinearProgressIndicator(minHeight: 2),
                if (stats == null && isLoading)
                  const _DashboardLoadingState()
                else if (stats == null && error != null)
                  _DashboardErrorState(message: error!, onRetry: onRefresh)
                else if (stats != null && hasRightRail)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 7,
                        child: _buildMainColumn(context, stats!),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        flex: 3,
                        child: _buildRightRail(context, stats!),
                      ),
                    ],
                  )
                else if (stats != null) ...[
                  _buildMainColumn(context, stats!),
                  const SizedBox(height: 18),
                  _buildRightRail(context, stats!),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainColumn(BuildContext context, DashboardStats stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _LatestScanCard(scan: stats.latestScan),
        const SizedBox(height: 18),
        _StatisticsGrid(stats: stats),
        const SizedBox(height: 18),
        _RecentScansCard(
          scans: stats.recentScans,
          compact: !isWide,
          onViewAll: () => onNavigate('Scan History'),
        ),
        const SizedBox(height: 18),
        _ExtensionBanner(onLearnMore: onOpenExtensionGuide),
      ],
    );
  }

  Widget _buildRightRail(BuildContext context, DashboardStats stats) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _RiskDistributionCard(stats: stats),
        const SizedBox(height: 18),
        _HighRiskCard(
          scans: stats.recentHighRisk,
          onViewAll: () => onNavigate('Scan History'),
        ),
        const SizedBox(height: 18),
        const _ScansOverTimeCard(),
      ],
    );
  }
}

class _MobileWelcomeHeader extends StatelessWidget {
  const _MobileWelcomeHeader({required this.userName});

  final String? userName;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'Welcome back, ${userName ?? 'there'}',
      subtitle: "Here's what's happening with your security scans today.",
    );
  }
}

class _DashboardLoadingState extends StatelessWidget {
  const _DashboardLoadingState();

  @override
  Widget build(BuildContext context) {
    return const _DashboardCard(
      child: SizedBox(
        height: 190,
        child: Center(
          child: CircularProgressIndicator(color: _dashboardAccent),
        ),
      ),
    );
  }
}

class _DashboardErrorState extends StatelessWidget {
  const _DashboardErrorState({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _DashboardCard(
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: _dashboardRed, size: 38),
          const SizedBox(height: 12),
          Text(
            'Could not load dashboard data',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: _dashboardMuted),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
            style: FilledButton.styleFrom(backgroundColor: _dashboardAccent),
          ),
        ],
      ),
    );
  }
}

class _DashboardErrorBanner extends StatelessWidget {
  const _DashboardErrorBanner({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: const Color(0xFFFFF3F0),
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: _dashboardRed),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.navyBlue),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _dashboardBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080B1F3A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _LatestScanCard extends StatelessWidget {
  const _LatestScanCard({required this.scan});

  final DashboardLatestScan? scan;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Latest Scan Result',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          if (scan == null)
            Text(
              'No scans found yet. Your latest scan will appear here.',
              style: textTheme.bodyMedium?.copyWith(color: _dashboardMuted),
            )
          else
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _resultColor(scan!.result).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.shield_outlined,
                    color: _resultColor(scan!.result),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scan!.content,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.navyBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (scan!.details != null &&
                              scan!.details!.isNotEmpty)
                            scan!.details!,
                          'Scanned ${scan!.scannedAt}',
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: _dashboardMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${scan!.riskScore} / 100',
                      style: textTheme.titleMedium?.copyWith(
                        color: _resultColor(scan!.result),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      scan!.result,
                      style: textTheme.labelSmall?.copyWith(
                        color: _resultColor(scan!.result),
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _StatisticsGrid extends StatelessWidget {
  const _StatisticsGrid({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final statistics = [
      _StatisticData(
        label: 'Total Scans',
        value: '${stats.total}',
        note: 'All time',
        icon: Icons.bar_chart_rounded,
        color: _dashboardAccent,
      ),
      _StatisticData(
        label: 'Threats Detected',
        value: '${stats.threatCount}',
        note: 'Risk detections',
        icon: Icons.warning_amber_rounded,
        color: _dashboardRed,
      ),
      _StatisticData(
        label: 'Safe',
        value: '${stats.safe}',
        note: 'Clean results',
        icon: Icons.verified_user_outlined,
        color: _dashboardGreen,
      ),
      _StatisticData(
        label: 'Detection Rate',
        value: '${stats.detectionRate}%',
        note: 'Risk detections / total',
        icon: Icons.track_changes_rounded,
        color: _dashboardAccent,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 680 ? 4 : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: statistics.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: columns == 4 ? 1.2 : 1.45,
          ),
          itemBuilder: (context, index) =>
              _StatisticCard(data: statistics[index]),
        );
      },
    );
  }
}

class _StatisticData {
  const _StatisticData({
    required this.label,
    required this.value,
    required this.note,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final String note;
  final IconData icon;
  final Color color;
}

class _StatisticCard extends StatelessWidget {
  const _StatisticCard({required this.data});

  final _StatisticData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _DashboardCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  data.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelLarge?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(data.icon, color: data.color, size: 20),
            ],
          ),
          const Spacer(),
          Text(
            data.value,
            style: textTheme.headlineSmall?.copyWith(
              color: const Color(0xFF111827),
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(
                data.color == _dashboardRed
                    ? Icons.trending_up_rounded
                    : Icons.trending_up_rounded,
                size: 14,
                color: data.color,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  data.note,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(color: _dashboardMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RecentScansCard extends StatelessWidget {
  const _RecentScansCard({
    required this.scans,
    required this.compact,
    required this.onViewAll,
  });

  final List<DashboardScan> scans;
  final bool compact;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final useCompactLayout = compact || constraints.maxWidth < 620;
        return _DashboardCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent Scans',
                      style: textTheme.titleMedium?.copyWith(
                        color: AppColors.navyBlue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onViewAll,
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!useCompactLayout) ...[
                const _RecentScanTableHeader(),
                Divider(height: 1, color: _dashboardBorder),
              ],
              if (scans.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    'No recent scans to display.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: _dashboardMuted,
                    ),
                  ),
                )
              else
                for (var index = 0; index < scans.length; index++) ...[
                  _RecentScanRow(scan: scans[index], compact: useCompactLayout),
                  if (index < scans.length - 1)
                    Divider(height: 1, color: _dashboardBorder),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _RecentScanTableHeader extends StatelessWidget {
  const _RecentScanTableHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: _dashboardMuted);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: _recentContentFlex,
            child: _RecentScanHeaderCell(label: 'Content', style: style),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: _RecentScanHeaderCell(label: 'Type', style: style),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: _RecentScanHeaderCell(label: 'Risk Score', style: style),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: _RecentScanHeaderCell(label: 'Result', style: style),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: _RecentScanHeaderCell(label: 'Scanned At', style: style),
          ),
        ],
      ),
    );
  }
}

class _RecentScanHeaderCell extends StatelessWidget {
  const _RecentScanHeaderCell({required this.label, required this.style});

  final String label;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

class _RecentScanRow extends StatelessWidget {
  const _RecentScanRow({required this.scan, required this.compact});

  final DashboardScan scan;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusColor = _resultColor(scan.result);
    final type = _scanTypeLabel(scan.scanType);

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(
              type == 'URL' ? Icons.link_rounded : Icons.email_outlined,
              size: 19,
              color: _dashboardMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    scan.content,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.navyBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$type · ${scan.scannedAt} · ${scan.riskScore}/100',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    style: textTheme.bodySmall?.copyWith(
                      color: _dashboardMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: _StatusBadge(label: scan.result, color: statusColor),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Expanded(
            flex: _recentContentFlex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                scan.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                softWrap: true,
                style: textTheme.bodySmall?.copyWith(color: AppColors.navyBlue),
              ),
            ),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                type,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
              ),
            ),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '${scan.riskScore}/100',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: textTheme.bodySmall?.copyWith(color: statusColor),
              ),
            ),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: _StatusBadge(label: scan.result, color: statusColor),
              ),
            ),
          ),
          Expanded(
            flex: _recentColumnFlex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                scan.scannedAt,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
                style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Container(
          constraints: BoxConstraints(maxWidth: constraints.maxWidth),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: color, fontWeight: FontWeight.w700),
          ),
        );
      },
    );
  }
}

class _RiskDistributionCard extends StatelessWidget {
  const _RiskDistributionCard({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final risks = [
      _RiskData('High Risk', stats.highRisk, _dashboardRed),
      _RiskData('Medium Risk', stats.mediumRisk, _dashboardOrange),
      _RiskData('Low Risk', stats.lowRisk, _dashboardAmber),
      _RiskData('Safe', stats.safe, _dashboardGreen),
    ];

    return _DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Risk Distribution',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: SizedBox(
              width: 146,
              height: 146,
              child: CustomPaint(
                painter: _RiskDonutPainter(
                  high: stats.highRisk,
                  medium: stats.mediumRisk,
                  low: stats.lowRisk,
                  safe: stats.safe,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${stats.total}',
                        style: textTheme.headlineSmall?.copyWith(
                          color: AppColors.navyBlue,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'Total scans',
                        style: textTheme.labelSmall?.copyWith(
                          color: _dashboardMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final risk in risks)
            _RiskLegendRow(risk: risk, total: stats.total),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEFEDFF),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.shield_outlined,
                  color: _dashboardAccent,
                  size: 20,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stats.total == 0 ? 'Ready to protect' : 'Scan summary',
                        style: textTheme.labelLarge?.copyWith(
                          color: AppColors.navyBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        stats.total == 0
                            ? 'Your scan statistics will appear here.'
                            : 'Statistics are based on your saved scans.',
                        style: textTheme.bodySmall?.copyWith(
                          color: _dashboardMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskData {
  const _RiskData(this.label, this.count, this.color);

  final String label;
  final int count;
  final Color color;
}

class _RiskLegendRow extends StatelessWidget {
  const _RiskLegendRow({required this.risk, required this.total});

  final _RiskData risk;
  final int total;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final percentage = total == 0 ? 0 : (risk.count / total * 100).round();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: risk.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              risk.label,
              style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
            ),
          ),
          Text(
            '${risk.count} ($percentage%)',
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskDonutPainter extends CustomPainter {
  const _RiskDonutPainter({
    required this.high,
    required this.medium,
    required this.low,
    required this.safe,
  });

  final int high;
  final int medium;
  final int low;
  final int safe;

  @override
  void paint(Canvas canvas, Size size) {
    final total = high + medium + low + safe;
    if (total == 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final bounds = Rect.fromCircle(center: center, radius: radius - 9);
    final risks = [
      (high, _dashboardRed),
      (medium, _dashboardOrange),
      (low, _dashboardAmber),
      (safe, _dashboardGreen),
    ];
    var startAngle = -math.pi / 2;

    for (final (count, color) in risks) {
      final sweepAngle = count / total * math.pi * 2;
      canvas.drawArc(
        bounds,
        startAngle,
        sweepAngle,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _RiskDonutPainter oldDelegate) {
    return high != oldDelegate.high ||
        medium != oldDelegate.medium ||
        low != oldDelegate.low ||
        safe != oldDelegate.safe;
  }
}

class _HighRiskCard extends StatelessWidget {
  const _HighRiskCard({required this.scans, required this.onViewAll});

  final List<DashboardHighRiskScan> scans;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Recent High Risk Detections',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(onPressed: onViewAll, child: const Text('View all')),
            ],
          ),
          const SizedBox(height: 8),
          if (scans.isEmpty)
            Text(
              'No high-risk detections found.',
              style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
            )
          else
            for (var index = 0; index < scans.length; index++) ...[
              _HighRiskItem(scan: scans[index]),
              if (index < scans.length - 1)
                Divider(height: 1, color: _dashboardBorder),
            ],
        ],
      ),
    );
  }
}

class _HighRiskItem extends StatelessWidget {
  const _HighRiskItem({required this.scan});

  final DashboardHighRiskScan scan;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: _dashboardRed,
            size: 20,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  scan.content,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_scanTypeLabel(scan.scanType)} · ${scan.result} · '
                  '${scan.scannedAt}',
                  style: textTheme.labelSmall?.copyWith(color: _dashboardMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScansOverTimeCard extends StatelessWidget {
  const _ScansOverTimeCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _DashboardCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Scan timeline data is not available from the dashboard endpoint.',
            style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
          ),
        ],
      ),
    );
  }
}

class _ExtensionBanner extends StatelessWidget {
  const _ExtensionBanner({required this.onLearnMore});

  final VoidCallback onLearnMore;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return _DashboardCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEFEDFF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.shield_outlined, color: _dashboardAccent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Stay ahead of threats',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Use the existing Chrome extension with Gmail and Outlook.',
                  style: textTheme.bodySmall?.copyWith(color: _dashboardMuted),
                ),
              ],
            ),
          ),
          TextButton(onPressed: onLearnMore, child: const Text('Learn more')),
        ],
      ),
    );
  }
}

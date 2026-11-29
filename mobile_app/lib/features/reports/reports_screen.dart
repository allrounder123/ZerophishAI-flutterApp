import 'dart:async';
import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/widgets/dashboard_sidebar.dart';
import '../../widgets/mobile_app_navigation.dart';
import '../../widgets/account_menu_button.dart';
import '../dashboard/dashboard_service.dart';
import '../dashboard/widgets/dashboard_page_heading.dart';
import '../history/scan_history_service.dart';
import 'reports_service.dart';

Color get _reportsBackground => AppColors.pageBackground;
const _reportsAccent = Color(0xFF635BFF);
Color get _reportsBorder => AppColors.border;
Color get _reportsMuted => AppColors.muted;
const _reportsGreen = Color(0xFF10A87A);
const _reportsRed = Color(0xFFEF4444);

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({
    required this.onNavigate,
    this.reportsService,
    this.reportDownloader,
    super.key,
  });

  final ValueChanged<String> onNavigate;
  final ReportsService? reportsService;
  final Future<void> Function(String name, Uint8List bytes)? reportDownloader;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  AuthService? _authService;
  late final ReportsService _reportsService = _createReportsService();

  DashboardStats? _stats;
  bool _isLoading = true;
  bool _isGenerating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadReports());
  }

  @override
  void dispose() {
    _authService?.close();
    super.dispose();
  }

  ReportsService _createReportsService() {
    final injectedService = widget.reportsService;
    if (injectedService != null) return injectedService;

    final apiService = ApiService();
    final authService = AuthService(apiService: apiService);
    _authService = authService;
    return ReportsService(
      dashboardService: DashboardService(
        apiService: apiService,
        authService: authService,
      ),
      scanHistoryService: ScanHistoryService(
        apiService: apiService,
        authService: authService,
      ),
    );
  }

  Future<void> _loadReports() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final stats = await _reportsService.fetchStats();
      if (mounted) setState(() => _stats = stats);
    } on DashboardServiceException catch (error) {
      _handleLoadError(error.message, error.statusCode);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleLoadError(String message, int? statusCode) {
    if (!mounted) return;
    if (statusCode == 401) {
      Navigator.of(context).pushNamedAndRemoveUntil<void>(
        AppRoutes.login,
        (route) => route.settings.name == AppRoutes.home,
      );
      return;
    }
    setState(() => _error = message);
  }

  Future<void> _generateReport() async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      final scans = await _reportsService.fetchScans();
      if (!mounted) return;
      if (scans.isEmpty) {
        _showMessage('No scan records are available to export.');
        return;
      }

      final now = DateTime.now();
      final date =
          '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final name = 'ZeroPhish_Scan_Report_$date';
      final bytes = Uint8List.fromList(
        utf8.encode(ReportsService.buildCsv(scans)),
      );
      final reportDownloader = widget.reportDownloader;
      if (reportDownloader != null) {
        await reportDownloader(name, bytes);
      } else {
        final savedLocation = await FileSaver.instance.saveFile(
          name: name,
          bytes: bytes,
          fileExtension: 'csv',
          mimeType: MimeType.csv,
        );
        if (savedLocation.startsWith('Something went wrong')) {
          throw ReportDownloadException(savedLocation);
        }
      }
      if (mounted) _showMessage('Scan report downloaded.');
    } on ScanHistoryServiceException catch (error) {
      _handleLoadError(error.message, error.statusCode);
    } on PlatformException catch (error) {
      if (mounted) {
        _showMessage(error.message ?? 'Could not save the scan report.');
      }
    } on UnsupportedError catch (error) {
      if (mounted) {
        _showMessage(
          error.message ?? 'Report saving is not supported on this platform.',
        );
      }
    } on ReportDownloadException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isGenerating = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _handleNavigation(String section) {
    if (section != 'Reports') widget.onNavigate(section);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return _buildWideLayout(context);
        }
        return _buildMobileLayout(context);
      },
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    return Scaffold(
      backgroundColor: _reportsBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'Reports',
              onSelected: _handleNavigation,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                const _ReportsHeader(isWide: true),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: _buildReportContent(context, isWide: true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return Scaffold(
      backgroundColor: _reportsBackground,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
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
            onPressed: () => widget.onNavigate('Dashboard'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          AccountMenuButton(
            onOpenSettings: () => widget.onNavigate('Settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: DashboardSidebar(
            isDrawer: true,
            selectedSection: 'Reports',
            onSelected: _handleNavigation,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _ReportsHeader(),
            const SizedBox(height: 18),
            _buildReportContent(context, isWide: false),
          ],
        ),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'Reports',
        onSelected: _handleNavigation,
      ),
    );
  }

  Widget _buildReportContent(BuildContext context, {required bool isWide}) {
    final stats = _stats;
    if (stats == null) {
      if (_isLoading) {
        return const SizedBox(
          height: 280,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return SizedBox(
        height: 280,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error ?? 'Report statistics are unavailable.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loadReports,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isLoading) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: TextStyle(color: _reportsRed)),
          ),
        _ReportSummarySection(stats: stats),
        const SizedBox(height: 18),
        _ScheduledReportsCard(
          isWide: isWide,
          isGenerating: _isGenerating,
          onGenerate: _generateReport,
        ),
      ],
    );
  }
}

class _ReportsHeader extends StatelessWidget {
  const _ReportsHeader({this.isWide = false});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'Generated Reports',
      subtitle:
          'Review account totals and export up to 500 latest saved scans.',
      isWide: isWide,
    );
  }
}

class _ReportSummarySection extends StatelessWidget {
  const _ReportSummarySection({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final reportStats = [
      _ReportStat(
        label: 'Total scans',
        value: stats.total.toString(),
        icon: Icons.fact_check_outlined,
        color: _reportsAccent,
      ),
      _ReportStat(
        label: 'Safe scans',
        value: stats.safe.toString(),
        icon: Icons.verified_user_outlined,
        color: _reportsGreen,
      ),
      _ReportStat(
        label: 'Phishing detected',
        value: stats.threatCount.toString(),
        icon: Icons.gpp_bad_outlined,
        color: _reportsRed,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = constraints.maxWidth >= 760
                ? (constraints.maxWidth - 24) / 3
                : (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final stat in reportStats)
                  SizedBox(
                    width: itemWidth,
                    child: _ReportStatCard(stat: stat),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        _SecuritySummaryCard(stats: stats),
      ],
    );
  }
}

class _ReportStat {
  const _ReportStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
}

class ReportDownloadException implements Exception {
  const ReportDownloadException(this.message);

  final String message;
}

class _ReportStatCard extends StatelessWidget {
  const _ReportStatCard({required this.stat});

  final _ReportStat stat;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _reportCardDecoration,
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: stat.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(stat.icon, color: stat.color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stat.value,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  stat.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: _reportsMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SecuritySummaryCard extends StatelessWidget {
  const _SecuritySummaryCard({required this.stats});

  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final safePercent = stats.total == 0
        ? 0
        : (stats.safe * 100 / stats.total).round();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F6FF),
        border: Border.all(color: const Color(0xFFD8E7FC)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.insights_rounded, color: _reportsAccent, size: 21),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Security Summary',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  stats.total == 0
                      ? 'No saved scan records are available for this account.'
                      : '${stats.safe} of ${stats.total} saved scans '
                            '($safePercent%) were classified as safe. '
                            '${stats.highRisk} were high-risk detections.',
                  style: textTheme.bodySmall?.copyWith(
                    color: _reportsMuted,
                    height: 1.45,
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

class _ScheduledReportsCard extends StatelessWidget {
  const _ScheduledReportsCard({
    required this.isWide,
    required this.isGenerating,
    required this.onGenerate,
  });

  final bool isWide;
  final bool isGenerating;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(isWide ? 24 : 16),
      decoration: _reportCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isWide)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Scheduled Reports',
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.navyBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _buildActions(context),
              ],
            )
          else ...[
            Text(
              'Scheduled Reports',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            _buildActions(context),
          ],
          const SizedBox(height: 16),
          _buildEmptyState(context),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    return FilledButton.icon(
      onPressed: isGenerating ? null : onGenerate,
      icon: isGenerating
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.white,
              ),
            )
          : const Icon(Icons.add_rounded, size: 18),
      label: Text(isGenerating ? 'Generating...' : 'New Report'),
      style: FilledButton.styleFrom(
        backgroundColor: _reportsAccent,
        foregroundColor: AppColors.white,
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 18),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        border: Border.all(color: _reportsBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Icon(Icons.event_busy_rounded, size: 26, color: _reportsMuted),
          const SizedBox(height: 8),
          Text(
            'No scheduled reports',
            style: textTheme.titleSmall?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'No scheduled reports are configured for this account.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: _reportsMuted),
          ),
        ],
      ),
    );
  }
}

BoxDecoration get _reportCardDecoration => BoxDecoration(
  color: AppColors.surface,
  border: Border.fromBorderSide(BorderSide(color: _reportsBorder)),
  borderRadius: BorderRadius.circular(10),
  boxShadow: [
    BoxShadow(color: Color(0x080B1F3A), blurRadius: 8, offset: Offset(0, 2)),
  ],
);

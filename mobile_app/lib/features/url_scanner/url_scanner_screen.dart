import 'package:flutter/material.dart';

import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/scan_service.dart';
import '../../core/theme/app_colors.dart';
import '../../widgets/scan_request_error.dart';
import '../../widgets/mobile_app_navigation.dart';
import '../../widgets/account_menu_button.dart';
import '../dashboard/widgets/dashboard_sidebar.dart';
import '../dashboard/widgets/dashboard_page_heading.dart';
import '../history/history_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../threat_intelligence/threat_intelligence_screen.dart';

Color get _urlScanBackground => AppColors.pageBackground;
const _urlScanAccent = Color(0xFF635BFF);
Color get _urlScanBorder => AppColors.border;
Color get _urlScanMuted => AppColors.muted;
const _urlScanGreen = Color(0xFF10A87A);
const _urlScanRed = Color(0xFFEF4444);
const _urlScanAmber = Color(0xFFF59E0B);
const _urlExamples = [
  'https://google.com',
  'https://amazon.com',
  'http://paypal-update.example.com',
];

class UrlScannerScreen extends StatefulWidget {
  const UrlScannerScreen({
    required this.onOpenEmailScan,
    this.onOpenDashboard,
    this.onNavigate,
    super.key,
  });

  final VoidCallback onOpenEmailScan;
  final VoidCallback? onOpenDashboard;
  final ValueChanged<String>? onNavigate;

  @override
  State<UrlScannerScreen> createState() => _UrlScannerScreenState();
}

class _UrlScannerScreenState extends State<UrlScannerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _urlController = TextEditingController();
  late final _apiService = ApiService();
  late final _authService = AuthService(apiService: _apiService);
  late final _scanService = ScanService(
    apiService: _apiService,
    authService: _authService,
  );

  ScanResult? _result;
  String? _error;
  String? _lastScanContent;
  bool _isScanning = false;

  @override
  void dispose() {
    _urlController.dispose();
    _authService.close();
    super.dispose();
  }

  String _normalizedUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.contains('://')) return trimmed;
    return 'https://$trimmed';
  }

  String? _validateUrl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a URL to analyze';

    final uri = Uri.tryParse(_normalizedUrl(trimmed));
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme.toLowerCase())) {
      return 'Enter a valid website address';
    }
    if (RegExp(r'\s').hasMatch(trimmed)) {
      return 'A URL cannot contain spaces';
    }
    return null;
  }

  Future<void> _scanUrl() async {
    if (_isScanning || !_formKey.currentState!.validate()) return;

    await _performScan(_normalizedUrl(_urlController.text));
  }

  Future<void> _performScan(String content) async {
    setState(() {
      _isScanning = true;
      _result = null;
      _error = null;
      _lastScanContent = content;
    });

    try {
      final result = await _scanService.scan(
        content: content,
        scanType: 'URL',
      );
      if (mounted) setState(() => _result = result);
    } on ScanServiceException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  void _selectExample(String url) {
    setState(() {
      _urlController.text = url;
      _result = null;
      _error = null;
    });
  }

  Future<void> _retryScan() async {
    final content = _lastScanContent;
    if (content != null && !_isScanning) await _performScan(content);
  }

  void _clearUrl() {
    _formKey.currentState?.reset();
    _urlController.clear();
    setState(() {
      _result = null;
      _error = null;
      _lastScanContent = null;
    });
  }

  void _handleNavigation(BuildContext context, String section) {
    final onNavigate = widget.onNavigate;
    if (onNavigate != null) {
      onNavigate(section);
      return;
    }

    if (section == 'Dashboard') {
      if (widget.onOpenDashboard != null) {
        widget.onOpenDashboard!();
      } else {
        Navigator.of(context).maybePop();
      }
    } else if (section == 'Email Scan') {
      widget.onOpenEmailScan();
    } else if (section != 'URL Scanner') {
      if (section == 'Scan History') {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HistoryScreen(
              onNavigate: (destination) =>
                  _handleNavigation(context, destination),
            ),
          ),
        );
        return;
      }
      if (section == 'Threat Intelligence') {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ThreatIntelligenceScreen(
              onNavigate: (destination) =>
                  _handleNavigation(context, destination),
            ),
          ),
        );
        return;
      }
      if (section == 'Reports') {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReportsScreen(
              onNavigate: (destination) =>
                  _handleNavigation(context, destination),
            ),
          ),
        );
        return;
      }
      if (section == 'Settings') {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SettingsScreen(
              onNavigate: (destination) =>
                  _handleNavigation(context, destination),
            ),
          ),
        );
        return;
      }
      _showPlaceholder(context, section);
    }
  }

  void _showPlaceholder(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature is a placeholder for now.')),
      );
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
      backgroundColor: _urlScanBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'URL Scanner',
              onSelected: (section) => _handleNavigation(context, section),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _UrlScannerHeader(
                  isWide: true,
                  onHelp: () => _showPlaceholder(context, 'Help & Guide'),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: _buildScannerPanels(context, isWide: true),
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
      backgroundColor: _urlScanBackground,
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
            onPressed: () => _showPlaceholder(context, 'Notifications'),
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
            selectedSection: 'URL Scanner',
            onSelected: (section) => _handleNavigation(context, section),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _UrlScannerHeader(
              onHelp: () => _showPlaceholder(context, 'Help & Guide'),
            ),
            const SizedBox(height: 18),
            _buildScannerPanels(context, isWide: false),
          ],
        ),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'URL Scanner',
        onSelected: (section) => _handleNavigation(context, section),
      ),
    );
  }

  Widget _buildScannerPanels(BuildContext context, {required bool isWide}) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _buildUrlInputCard(context, isWide: true)),
          const SizedBox(width: 18),
          Expanded(child: _buildResultCard(isWide: true)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildUrlInputCard(context, isWide: false),
        const SizedBox(height: 16),
        _buildResultCard(isWide: false),
      ],
    );
  }

  Widget _buildUrlInputCard(BuildContext context, {required bool isWide}) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _urlCardDecoration(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter URL to Analyze',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildUrlField()),
                  const SizedBox(width: 12),
                  _buildScanButton(),
                ],
              )
            else ...[
              _buildUrlField(),
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: _buildScanButton()),
            ],
            const SizedBox(height: 18),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  'Try examples:',
                  style: textTheme.bodySmall?.copyWith(color: _urlScanMuted),
                ),
                for (final example in _urlExamples)
                  ActionChip(
                    label: Text(
                      example,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: _isScanning
                        ? null
                        : () => _selectExample(example),
                    backgroundColor: const Color(0xFFEEF4FF),
                    side: BorderSide.none,
                    labelStyle: textTheme.labelSmall?.copyWith(
                      color: _urlScanAccent,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isScanning ? null : _clearUrl,
                style: TextButton.styleFrom(
                  foregroundColor: _urlScanAccent,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('Clear all'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUrlField() {
    return TextFormField(
      controller: _urlController,
      validator: _validateUrl,
      onChanged: (_) {
        if (_result != null || _error != null) {
          setState(() {
            _result = null;
            _error = null;
          });
        }
      },
      keyboardType: TextInputType.url,
      textInputAction: TextInputAction.go,
      autocorrect: false,
      enableSuggestions: false,
      onFieldSubmitted: (_) => _scanUrl(),
      style: TextStyle(color: AppColors.navyBlue, fontSize: 14),
      decoration: InputDecoration(
        hintText: 'https://example.com',
        prefixIcon: Icon(
          Icons.link_rounded,
          color: _urlScanMuted,
          size: 20,
        ),
        suffixIcon: _urlController.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear URL',
                onPressed: _isScanning
                    ? null
                    : () {
                        _urlController.clear();
                        setState(() {
                          _result = null;
                          _error = null;
                        });
                      },
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
        filled: true,
        fillColor: AppColors.subtleSurface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: _urlScanBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide(color: _urlScanBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _urlScanAccent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _urlScanRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: _urlScanRed, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildScanButton() {
    return SizedBox(
      height: 50,
      child: FilledButton.icon(
        onPressed: _isScanning ? null : _scanUrl,
        style: FilledButton.styleFrom(
          backgroundColor: _urlScanAccent,
          foregroundColor: AppColors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        icon: _isScanning
            ? const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.white,
                ),
              )
            : const Icon(Icons.bolt_rounded, size: 19),
        label: Text(_isScanning ? 'Analyzing...' : 'Analyze URL'),
      ),
    );
  }

  Widget _buildResultCard({required bool isWide}) {
    return Container(
      constraints: BoxConstraints(minHeight: isWide ? 390 : 300),
      decoration: _urlCardDecoration(),
      child: _isScanning
          ? const _UrlScanningState()
          : _error != null
          ? ScanRequestError(message: _error!, onRetry: _retryScan)
          : _result == null
          ? const _AwaitingUrlState()
          : _UrlScanResultView(result: _result!),
    );
  }
}

class _UrlScannerHeader extends StatelessWidget {
  const _UrlScannerHeader({this.isWide = false, required this.onHelp});

  final bool isWide;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'URL Link Detector',
      subtitle: 'Check URLs for phishing, malware, and other online threats.',
      isWide: isWide,
      trailing: isWide
          ? OutlinedButton.icon(
              onPressed: onHelp,
              icon: const Icon(Icons.help_outline_rounded, size: 17),
              label: const Text('Help & Guide'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _urlScanMuted,
                side: BorderSide(color: _urlScanBorder),
              ),
            )
          : null,
    );
  }
}

class _AwaitingUrlState extends StatelessWidget {
  const _AwaitingUrlState();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFD),
                shape: BoxShape.circle,
                border: Border.all(color: _urlScanBorder),
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: Color(0xFFD5DDE8),
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Awaiting URL Analysis...',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Enter a website address to request a backend security analysis.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: _urlScanMuted,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UrlScanningState extends StatelessWidget {
  const _UrlScanningState();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 44,
              height: 44,
              child: CircularProgressIndicator(
                color: _urlScanAccent,
                strokeWidth: 4,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Analyzing URL...',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Submitting the URL for backend analysis.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: _urlScanMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _UrlScanResultView extends StatelessWidget {
  const _UrlScanResultView({required this.result});

  final ScanResult result;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isSafe = result.result == 'Safe';
    final statusColor = switch (result.result) {
      'Safe' => _urlScanGreen,
      'Low Risk' => _urlScanAmber,
      'Medium Risk' => const Color(0xFFF97316),
      _ => _urlScanRed,
    };
    final network = result.network;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isSafe ? Icons.verified_user_rounded : Icons.gpp_bad_rounded,
                color: statusColor,
                size: 23,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.result,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _RiskBadge(label: result.result, color: statusColor),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            result.content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: _urlScanMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 88,
                height: 88,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: result.riskScore.clamp(0, 100) / 100,
                        strokeWidth: 7,
                        backgroundColor: const Color(0xFFE8EDF4),
                        valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${result.riskScore}',
                          style: textTheme.headlineSmall?.copyWith(
                            color: AppColors.navyBlue,
                            fontWeight: FontWeight.w800,
                            height: 1,
                          ),
                        ),
                        Text(
                          '/100',
                          style: textTheme.labelSmall?.copyWith(
                            color: _urlScanMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.result,
                      style: textTheme.titleLarge?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Analysis engine: ${result.engine}',
                      style: textTheme.bodySmall?.copyWith(
                        color: _urlScanMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Backend Analysis',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            result.details,
            style: textTheme.bodySmall?.copyWith(
              color: const Color(0xFF334155),
              height: 1.4,
            ),
          ),
          if (result.reasoning.isNotEmpty) ...[
            const SizedBox(height: 14),
            _UrlSubheading(title: 'AI Reasoning'),
            const SizedBox(height: 6),
            Text(
              result.reasoning,
              style: textTheme.bodySmall?.copyWith(
                color: const Color(0xFF334155),
                height: 1.4,
              ),
            ),
          ],
          if (result.heuristicFlags.isNotEmpty) ...[
            const SizedBox(height: 14),
            _UrlSubheading(title: 'Heuristic Flags'),
            const SizedBox(height: 6),
            for (final flag in result.heuristicFlags)
              _UrlEvidenceRow(text: flag, color: statusColor),
          ],
          if (result.breakdown.isNotEmpty) ...[
            const SizedBox(height: 14),
            _UrlSubheading(title: 'Risk Breakdown'),
            const SizedBox(height: 6),
            for (final entry in result.breakdown.entries)
              _UrlDetailRow(
                icon: Icons.analytics_outlined,
                label: entry.key.replaceAll('_', ' '),
                value: '${entry.value}/100',
                color: _urlScanAccent,
              ),
          ],
          const SizedBox(height: 14),
          _UrlSubheading(title: 'Network Intelligence'),
          const SizedBox(height: 8),
          if (network == null)
            Text(
              'Network intelligence was not returned for this scan.',
              style: textTheme.bodySmall?.copyWith(color: _urlScanMuted),
            )
          else ...[
            _UrlDetailRow(
              icon: Icons.language_rounded,
              label: 'Domain',
              value: network.domain,
              color: _urlScanAccent,
            ),
            const SizedBox(height: 8),
            _UrlDetailRow(
              icon: Icons.dns_outlined,
              label: 'IP address',
              value: network.ipAddress ?? 'Unavailable',
              color: _urlScanAccent,
            ),
            const SizedBox(height: 8),
            _UrlDetailRow(
              icon: Icons.verified_user_outlined,
              label: 'SSL status',
              value: network.sslStatus,
              color: network.sslStatus == 'Valid / Trusted'
                  ? _urlScanGreen
                  : _urlScanAmber,
            ),
            const SizedBox(height: 8),
            _UrlDetailRow(
              icon: Icons.calendar_month_outlined,
              label: 'Domain age',
              value: network.domainAgeDays == null
                  ? 'Unavailable'
                  : '${network.domainAgeDays} days',
              color: _urlScanAccent,
            ),
            if (network.creationDate != null) ...[
              const SizedBox(height: 8),
              _UrlDetailRow(
                icon: Icons.event_outlined,
                label: 'Created',
                value: network.creationDate!,
                color: _urlScanAccent,
              ),
            ],
            const SizedBox(height: 12),
            _UrlSubheading(title: 'Redirects'),
            const SizedBox(height: 6),
            if (network.redirectChain.isEmpty)
              Text(
                'No redirects were returned.',
                style: textTheme.bodySmall?.copyWith(color: _urlScanMuted),
              )
            else
              for (final redirect in network.redirectChain)
                _UrlEvidenceRow(
                  text:
                      '${redirect.step}. ${redirect.url} · '
                      '${redirect.statusCode}'
                      '${redirect.isFinal == true ? ' · Final destination' : ''}',
                  color: _urlScanAccent,
                ),
            if (network.error != null && network.error!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                network.error!,
                style: textTheme.bodySmall?.copyWith(color: _urlScanMuted),
              ),
            ],
          ],
          const SizedBox(height: 14),
          for (final metadata in [
            if (result.id != null) 'Scan ID: ${result.id}',
            '${result.scanType} · ${result.scannedAt}',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                metadata,
                style: textTheme.labelSmall?.copyWith(color: _urlScanMuted),
              ),
            ),
        ],
      ),
    );
  }
}

class _UrlSubheading extends StatelessWidget {
  const _UrlSubheading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: AppColors.navyBlue,
            fontWeight: FontWeight.w700,
          ),
    );
  }
}

class _UrlEvidenceRow extends StatelessWidget {
  const _UrlEvidenceRow({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: color, size: 17),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF334155),
                    height: 1.4,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UrlDetailRow extends StatelessWidget {
  const _UrlDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 9),
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: AppColors.navyBlue,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: _urlScanMuted),
          ),
        ),
      ],
    );
  }
}

class _RiskBadge extends StatelessWidget {
  const _RiskBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

BoxDecoration _urlCardDecoration() {
  return BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: _urlScanBorder),
    boxShadow: const [
      BoxShadow(color: Color(0x080B1F3A), blurRadius: 8, offset: Offset(0, 2)),
    ],
  );
}

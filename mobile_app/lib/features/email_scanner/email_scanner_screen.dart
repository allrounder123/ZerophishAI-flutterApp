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
import '../url_scanner/url_scanner_screen.dart';

Color get _emailScanBackground => AppColors.pageBackground;
const _emailScanAccent = Color(0xFF635BFF);
Color get _emailScanBorder => AppColors.border;
Color get _emailScanMuted => AppColors.muted;
const _emailScanGreen = Color(0xFF10A87A);
const _emailScanRed = Color(0xFFEF4444);

class EmailScannerScreen extends StatefulWidget {
  const EmailScannerScreen({this.onOpenDashboard, this.onNavigate, super.key});

  final VoidCallback? onOpenDashboard;
  final ValueChanged<String>? onNavigate;

  @override
  State<EmailScannerScreen> createState() => _EmailScannerScreenState();
}

class _EmailScannerScreenState extends State<EmailScannerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _senderController = TextEditingController();
  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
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
    _senderController.dispose();
    _subjectController.dispose();
    _messageController.dispose();
    _authService.close();
    super.dispose();
  }

  Future<void> _scanMessage() async {
    if (_isScanning || !_formKey.currentState!.validate()) return;

    final scanContent = [
      if (_senderController.text.trim().isNotEmpty)
        'From: ${_senderController.text.trim()}',
      if (_subjectController.text.trim().isNotEmpty)
        'Subject: ${_subjectController.text.trim()}',
      _messageController.text.trim(),
    ].join('\n');
    await _performScan(scanContent);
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
        scanType: 'Email',
      );
      if (mounted) setState(() => _result = result);
    } on ScanServiceException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _retryScan() async {
    final content = _lastScanContent;
    if (content != null && !_isScanning) await _performScan(content);
  }

  String? _validateSender(String? value) {
    final sender = value?.trim() ?? '';
    if (sender.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(sender)) {
      return 'Enter a valid sender email';
    }
    return null;
  }

  String? _validateMessage(String? value) {
    final message = value?.trim() ?? '';
    if (message.isEmpty) return 'Paste an email or message to scan';
    if (message.length < 10) return 'Enter at least 10 characters';
    return null;
  }

  void _invalidateDisplayedResult() {
    if (_result != null || _error != null) {
      setState(() {
        _result = null;
        _error = null;
      });
    }
  }

  void _clearForm() {
    _formKey.currentState?.reset();
    _senderController.clear();
    _subjectController.clear();
    _messageController.clear();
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
      return;
    }
    if (section == 'Email Scan') return;
    if (section == 'URL Scanner') {
      final emailRoute = ModalRoute.of(context);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => UrlScannerScreen(
            onOpenDashboard: widget.onOpenDashboard,
            onOpenEmailScan: () {
              if (emailRoute != null) {
                Navigator.of(context).popUntil((route) => route == emailRoute);
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
        ),
      );
      return;
    }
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
      backgroundColor: _emailScanBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'Email Scan',
              onSelected: (section) => _handleNavigation(context, section),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _EmailScannerHeader(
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
      backgroundColor: _emailScanBackground,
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
            selectedSection: 'Email Scan',
            onSelected: (section) => _handleNavigation(context, section),
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _EmailScannerHeader(
              onHelp: () => _showPlaceholder(context, 'Help & Guide'),
            ),
            const SizedBox(height: 18),
            _buildScannerPanels(context, isWide: false),
          ],
        ),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'Email Scan',
        onSelected: (section) => _handleNavigation(context, section),
      ),
    );
  }

  Widget _buildScannerPanels(BuildContext context, {required bool isWide}) {
    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _buildEmailInputCard(context, isWide: true)),
          const SizedBox(width: 18),
          Expanded(child: _buildResultCard(context, isWide: true)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildEmailInputCard(context, isWide: false),
        const SizedBox(height: 16),
        _buildResultCard(context, isWide: false),
      ],
    );
  }

  Widget _buildEmailInputCard(BuildContext context, {required bool isWide}) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: _cardDecoration(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(
                'Email Content',
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.navyBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  _MetadataField(
                    label: 'FROM',
                    controller: _senderController,
                    hint: 'sender@example.com',
                    validator: _validateSender,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _invalidateDisplayedResult(),
                  ),
                  const SizedBox(height: 6),
                  _MetadataField(
                    label: 'SUBJECT',
                    controller: _subjectController,
                    hint: 'Email subject line',
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _invalidateDisplayedResult(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
              child: TextFormField(
                controller: _messageController,
                validator: _validateMessage,
                onChanged: (_) => _invalidateDisplayedResult(),
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                minLines: isWide ? 12 : 8,
                maxLines: isWide ? 18 : 12,
                style: TextStyle(
                  color: AppColors.navyBlue,
                  fontFamily: 'monospace',
                  fontSize: 13,
                  height: 1.5,
                ),
                decoration: InputDecoration(
                  hintText: 'Paste a URL, the raw email source code, headers, or body text here...',
                  hintStyle: TextStyle(
                    color: _emailScanMuted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                  filled: true,
                  fillColor: AppColors.subtleSurface,
                  alignLabelWithHint: true,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: _emailScanBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide(color: _emailScanBorder),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(
                      color: _emailScanAccent,
                      width: 1.5,
                    ),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(color: _emailScanRed),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: const BorderSide(
                      color: _emailScanRed,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Divider(height: 1, color: _emailScanBorder),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: _isScanning ? null : _clearForm,
                    style: TextButton.styleFrom(
                      foregroundColor: _emailScanMuted,
                    ),
                    child: const Text('Clear'),
                  ),
                  FilledButton.icon(
                    onPressed: _isScanning ? null : _scanMessage,
                    style: FilledButton.styleFrom(
                      backgroundColor: _emailScanAccent,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(144, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    icon: _isScanning
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.bolt_rounded, size: 19),
                    label: Text(_isScanning ? 'Scanning...' : 'Scan now'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, {required bool isWide}) {
    return Container(
      constraints: BoxConstraints(minHeight: isWide ? 520 : 300),
      decoration: _cardDecoration(),
      child: _isScanning
          ? const _ScanningState()
          : _error != null
          ? ScanRequestError(message: _error!, onRetry: _retryScan)
          : _result == null
          ? const _AwaitingContentState()
          : _EmailScanResultView(result: _result!),
    );
  }
}

class _EmailScannerHeader extends StatelessWidget {
  const _EmailScannerHeader({this.isWide = false, required this.onHelp});

  final bool isWide;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'Email & Message Scanner',
      subtitle: 'Analyze links, emails, and messages for potential threats.',
      isWide: isWide,
      trailing: isWide
          ? OutlinedButton.icon(
              onPressed: onHelp,
              icon: const Icon(Icons.help_outline_rounded, size: 17),
              label: const Text('Help & Guide'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _emailScanMuted,
                side: BorderSide(color: _emailScanBorder),
              ),
            )
          : null,
    );
  }
}

class _MetadataField extends StatelessWidget {
  const _MetadataField({
    required this.label,
    required this.controller,
    required this.hint,
    this.validator,
    this.keyboardType,
    this.textInputAction,
    this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 70,
          child: Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: _emailScanMuted,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ),
        Expanded(
          child: TextFormField(
            controller: controller,
            validator: validator,
            onChanged: onChanged,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.navyBlue),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: textTheme.bodyMedium?.copyWith(color: _emailScanMuted),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              isDense: true,
            ),
          ),
        ),
      ],
    );
  }
}

class _AwaitingContentState extends StatelessWidget {
  const _AwaitingContentState();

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
                color: const Color(0xFFF5F7FB),
                shape: BoxShape.circle,
                border: Border.all(color: _emailScanBorder),
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: Color(0xFFCBD5E1),
                size: 30,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Awaiting Content',
              style: textTheme.titleLarge?.copyWith(
                color: const Color(0xFF1E293B),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: Text(
                'Paste an email or message on the left. The analysis will appear here.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: _emailScanMuted,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScanningState extends StatelessWidget {
  const _ScanningState();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 46,
              height: 46,
              child: CircularProgressIndicator(
                strokeWidth: 4,
                color: _emailScanAccent,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Analyzing message...',
              style: textTheme.titleMedium?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Submitting the message for backend analysis.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: _emailScanMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmailScanResultView extends StatelessWidget {
  const _EmailScanResultView({required this.result});

  final ScanResult result;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isSafe = result.result == 'Safe';
    final statusColor = switch (result.result) {
      'Safe' => _emailScanGreen,
      'Low Risk' => const Color(0xFFF59E0B),
      'Medium Risk' => const Color(0xFFF97316),
      _ => _emailScanRed,
    };

    return Padding(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isSafe ? Icons.verified_user_rounded : Icons.gpp_bad_rounded,
                color: statusColor,
                size: 24,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  result.result,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              SizedBox(
                width: 92,
                height: 92,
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
                            color: _emailScanMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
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
                        color: _emailScanMuted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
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
            const SizedBox(height: 16),
            Text(
              'AI Reasoning',
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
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
            const SizedBox(height: 16),
            Text(
              'Heuristic Flags',
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final flag in result.heuristicFlags)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    color: statusColor,
                    size: 19,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      flag,
                      style: textTheme.bodyMedium?.copyWith(
                        color: const Color(0xFF334155),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (result.breakdown.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Risk Breakdown',
              style: textTheme.titleSmall?.copyWith(
                color: AppColors.navyBlue,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final entry in result.breakdown.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.key.replaceAll('_', ' '),
                        style: textTheme.bodySmall?.copyWith(
                          color: _emailScanMuted,
                        ),
                      ),
                    ),
                    Text(
                      '${entry.value}/100',
                      style: textTheme.labelMedium?.copyWith(
                        color: AppColors.navyBlue,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 12),
          Text(
            [
              if (result.id != null) 'Scan ID: ${result.id}',
              '${result.scanType} · ${result.scannedAt}',
            ].join(' · '),
            style: textTheme.labelSmall?.copyWith(color: _emailScanMuted),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: _emailScanBorder),
    boxShadow: const [
      BoxShadow(color: Color(0x080B1F3A), blurRadius: 8, offset: Offset(0, 2)),
    ],
  );
}

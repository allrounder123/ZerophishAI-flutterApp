import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/navigation/app_route_observer.dart';
import '../../core/navigation/app_routes.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/theme/app_colors.dart';
import '../../widgets/mobile_app_navigation.dart';
import '../../widgets/account_menu_button.dart';
import '../../widgets/scan_request_error.dart';
import '../dashboard/widgets/dashboard_sidebar.dart';
import '../dashboard/widgets/dashboard_page_heading.dart';
import 'scan_history_service.dart';

Color get _historyBackground => AppColors.pageBackground;
const _historyAccent = Color(0xFF635BFF);
Color get _historyBorder => AppColors.border;
Color get _historyMuted => AppColors.muted;
const _historyGreen = Color(0xFF10A87A);
const _historyRed = Color(0xFFEF4444);

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({required this.onNavigate, super.key});

  final ValueChanged<String> onNavigate;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> with RouteAware {
  final _searchController = TextEditingController();
  late final _apiService = ApiService();
  late final _authService = AuthService(apiService: _apiService);
  late final _historyService = ScanHistoryService(
    apiService: _apiService,
    authService: _authService,
  );
  List<ScanHistoryRecord> _records = [];
  String _typeFilter = 'All types';
  String _resultFilter = 'All results';
  bool _isLoading = true;
  String? _error;
  ModalRoute<dynamic>? _observedRoute;

  @override
  void initState() {
    super.initState();
    unawaited(_loadHistory());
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
    unawaited(_loadHistory());
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _searchController.dispose();
    _authService.close();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final records = await _historyService.fetchHistory();
      if (mounted) setState(() => _records = records);
    } on ScanHistoryServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
        return;
      }
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<ScanHistoryRecord> get _filteredRecords {
    final query = _searchController.text.trim().toLowerCase();
    return _records.where((record) {
      final matchesType = _typeFilter == 'All types' ||
          _scanTypeLabel(record.scanType) == _typeFilter;
      final matchesResult =
          _resultFilter == 'All results' ||
          (_resultFilter == 'Safe' && record.result == 'Safe') ||
          (_resultFilter == 'Risky' && record.result != 'Safe');
      final matchesSearch =
          query.isEmpty ||
          record.content.toLowerCase().contains(query) ||
          record.scanType.toLowerCase().contains(query) ||
          record.result.toLowerCase().contains(query) ||
          (record.details?.toLowerCase().contains(query) ?? false);
      return matchesType && matchesResult && matchesSearch;
    }).toList();
  }

  Future<void> _openFilters() async {
    final filters = await showDialog<_HistoryFilters>(
      context: context,
      builder: (_) => _HistoryFilterDialog(
        typeFilter: _typeFilter,
        resultFilter: _resultFilter,
      ),
    );
    if (filters == null || !mounted) return;
    setState(() {
      _typeFilter = filters.type;
      _resultFilter = filters.result;
    });
  }

  void _handleNavigation(String section) {
    if (section == 'Scan History') return;
    widget.onNavigate(section);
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
      backgroundColor: _historyBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'Scan History',
              onSelected: _handleNavigation,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _HistoryHeader(
                  isWide: true,
                  onHelp: () => _showPlaceholder(context, 'Help & Guide'),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _loadHistory,
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(22),
                      child: _buildHistoryCard(context, isWide: true),
                    ),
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
      backgroundColor: _historyBackground,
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
            onOpenSettings: () => widget.onNavigate('Settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: DashboardSidebar(
            isDrawer: true,
            selectedSection: 'Scan History',
            onSelected: _handleNavigation,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadHistory,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HistoryHeader(
                onHelp: () => _showPlaceholder(context, 'Help & Guide'),
              ),
              const SizedBox(height: 18),
              _buildHistoryCard(context, isWide: false),
            ],
          ),
        ),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'Scan History',
        onSelected: _handleNavigation,
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context, {required bool isWide}) {
    final textTheme = Theme.of(context).textTheme;
    final records = _filteredRecords;

    return Container(
      padding: EdgeInsets.all(isWide ? 24 : 16),
      decoration: _historyCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isWide)
            Row(
              children: [
                Text(
                  'Scan Logs',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 14),
                _CountBadge(count: _records.length),
                const Spacer(),
                _buildSearchField(),
                const SizedBox(width: 10),
                _buildFilterButton(),
                const SizedBox(width: 8),
                _buildRefreshButton(),
              ],
            )
          else ...[
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Text(
                  'Scan Logs',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _CountBadge(count: _records.length),
              ],
            ),
            const SizedBox(height: 16),
            _buildSearchField(),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _buildFilterButton()),
                const SizedBox(width: 8),
                _buildRefreshButton(),
              ],
            ),
          ],
          const SizedBox(height: 24),
          if (_isLoading && _records.isEmpty)
            const _HistoryLoadingState()
          else if (_error != null && _records.isEmpty)
            ScanRequestError(
              message: _error!,
              onRetry: () => unawaited(_loadHistory()),
            )
          else ...[
            if (_isLoading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              _HistoryErrorBanner(
                message: _error!,
                onRetry: () => unawaited(_loadHistory()),
              ),
            if (records.isEmpty)
            _EmptyHistoryState(
              hasRecords: _records.isNotEmpty,
              hasSearchOrFilters: _hasActiveFilters,
            )
            else if (isWide)
              _buildTable(records)
            else
              _buildRecordCards(records),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Showing ${records.length} ${records.length == 1 ? 'entry' : 'entries'}',
                  style: textTheme.bodySmall?.copyWith(color: _historyMuted),
                ),
              ),
              if (isWide) ...[
                _PageButton(icon: Icons.chevron_left_rounded, onPressed: null),
                const SizedBox(width: 6),
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _historyAccent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    '1',
                    style: TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _PageButton(icon: Icons.chevron_right_rounded, onPressed: null),
              ],
            ],
          ),
        ],
      ),
    );
  }

  bool get _hasActiveFilters =>
      _searchController.text.trim().isNotEmpty ||
      _typeFilter != 'All types' ||
      _resultFilter != 'All results';

  Widget _buildSearchField() {
    return SizedBox(
      width: 245,
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: TextStyle(fontSize: 13, color: AppColors.navyBlue),
        decoration: InputDecoration(
          hintText: 'Search scans...',
          prefixIcon: const Icon(Icons.search_rounded, size: 19),
          suffixIcon: _searchController.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded, size: 17),
                ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: _historyBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: _historyBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _historyAccent),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterButton() {
    return OutlinedButton.icon(
      onPressed: _openFilters,
      icon: const Icon(Icons.tune_rounded, size: 17),
      label: const Text('Filters'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navyBlue,
        side: BorderSide(color: _historyBorder),
        minimumSize: const Size(0, 42),
      ),
    );
  }

  Widget _buildRefreshButton() {
    return IconButton(
      onPressed: _isLoading ? null : () => unawaited(_loadHistory()),
      tooltip: 'Refresh history',
      icon: const Icon(Icons.refresh_rounded),
      color: _historyAccent,
    );
  }

  Widget _buildTable(List<ScanHistoryRecord> records) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 44,
        dataRowMinHeight: 58,
        dataRowMaxHeight: 66,
        horizontalMargin: 10,
        columnSpacing: 24,
        headingTextStyle: TextStyle(
          color: _historyMuted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
        columns: const [
          DataColumn(label: Text('CONTENT')),
          DataColumn(label: Text('TYPE')),
          DataColumn(label: Text('RISK SCORE')),
          DataColumn(label: Text('RESULT')),
          DataColumn(label: Text('DETAILS')),
          DataColumn(label: Text('SCANNED AT')),
        ],
        rows: [
          for (final record in records)
            DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: 250,
                    child: Text(
                      record.content,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.navyBlue,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                DataCell(_TypeLabel(type: _scanTypeLabel(record.scanType))),
                DataCell(
                  _RiskScore(score: record.riskScore, result: record.result),
                ),
                DataCell(_ResultBadge(result: record.result)),
                DataCell(
                  SizedBox(
                    width: 220,
                    child: Text(
                      record.details ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _historyMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                DataCell(
                  Text(
                    record.scannedAt,
                    style: TextStyle(color: _historyMuted, fontSize: 12),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildRecordCards(List<ScanHistoryRecord> records) {
    return Column(
      children: [
        for (var index = 0; index < records.length; index++) ...[
          _HistoryRecordCard(record: records[index]),
          if (index < records.length - 1)
            Divider(height: 18, color: _historyBorder),
        ],
      ],
    );
  }

  void _showPlaceholder(BuildContext context, String feature) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('$feature is a placeholder for now.')),
      );
  }
}

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader({this.isWide = false, required this.onHelp});

  final bool isWide;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'Scan History',
      subtitle: 'Review and filter your authenticated scan records.',
      isWide: isWide,
      trailing: isWide
          ? OutlinedButton.icon(
              onPressed: onHelp,
              icon: const Icon(Icons.help_outline_rounded, size: 17),
              label: const Text('Help & Guide'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _historyMuted,
                side: BorderSide(color: _historyBorder),
              ),
            )
          : null,
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        border: Border.all(color: _historyBorder),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        '$count scans loaded',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: _historyMuted),
      ),
    );
  }
}

class _HistoryRecordCard extends StatelessWidget {
  const _HistoryRecordCard({required this.record});

  final ScanHistoryRecord record;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _TypeLabel(type: _scanTypeLabel(record.scanType)),
              const Spacer(),
              _ResultBadge(result: record.result),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            record.content,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (record.details != null && record.details!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              record.details!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: _historyMuted,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 15,
                color: _historyMuted,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  record.scannedAt,
                  style: textTheme.bodySmall?.copyWith(color: _historyMuted),
                ),
              ),
              _RiskScore(score: record.riskScore, result: record.result),
            ],
          ),
        ],
      ),
    );
  }
}

class _TypeLabel extends StatelessWidget {
  const _TypeLabel({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final isUrl = type == 'URL Scan';
    final icon = isUrl
        ? Icons.link_rounded
        : type == 'Message Scan'
        ? Icons.chat_bubble_outline_rounded
        : Icons.email_outlined;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 16,
          color: _historyMuted,
        ),
        const SizedBox(width: 6),
        Text(
          type,
          style: TextStyle(color: AppColors.navyBlue, fontSize: 12),
        ),
      ],
    );
  }
}

class _RiskScore extends StatelessWidget {
  const _RiskScore({required this.score, required this.result});

  final int score;
  final String result;

  @override
  Widget build(BuildContext context) {
    final color = _resultColor(result);
    return Text(
      '$score / 100',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: color, fontWeight: FontWeight.w700),
    );
  }
}

class _ResultBadge extends StatelessWidget {
  const _ResultBadge({required this.result});

  final String result;

  @override
  Widget build(BuildContext context) {
    final color = _resultColor(result);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        result,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _HistoryLoadingState extends StatelessWidget {
  const _HistoryLoadingState();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 190,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _historyAccent),
            const SizedBox(height: 14),
            Text(
              'Loading scan history...',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: _historyMuted,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryErrorBanner extends StatelessWidget {
  const _HistoryErrorBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F0),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: _historyRed, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.navyBlue,
                  ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _EmptyHistoryState extends StatelessWidget {
  const _EmptyHistoryState({
    required this.hasRecords,
    required this.hasSearchOrFilters,
  });

  final bool hasRecords;
  final bool hasSearchOrFilters;

  @override
  Widget build(BuildContext context) {
    final message = hasRecords && hasSearchOrFilters
        ? 'No scan history found. Try adjusting your search.'
        : 'Your scan history is empty.';
    return Container(
      height: 170,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: _historyBorder),
          bottom: BorderSide(color: _historyBorder),
        ),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: _historyMuted),
      ),
    );
  }
}

class _HistoryFilters {
  const _HistoryFilters({required this.type, required this.result});

  final String type;
  final String result;
}

class _HistoryFilterDialog extends StatefulWidget {
  const _HistoryFilterDialog({
    required this.typeFilter,
    required this.resultFilter,
  });

  final String typeFilter;
  final String resultFilter;

  @override
  State<_HistoryFilterDialog> createState() => _HistoryFilterDialogState();
}

class _HistoryFilterDialogState extends State<_HistoryFilterDialog> {
  late String _type = widget.typeFilter;
  late String _result = widget.resultFilter;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Filter scan history'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Scan type'),
            items: const [
              DropdownMenuItem(value: 'All types', child: Text('All types')),
              DropdownMenuItem(value: 'URL Scan', child: Text('URL scans')),
              DropdownMenuItem(value: 'Email Scan', child: Text('Email scans')),
              DropdownMenuItem(
                value: 'Message Scan',
                child: Text('Message scans'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _type = value);
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _result,
            decoration: const InputDecoration(labelText: 'Result'),
            items: const [
              DropdownMenuItem(
                value: 'All results',
                child: Text('All results'),
              ),
              DropdownMenuItem(value: 'Safe', child: Text('Safe')),
              DropdownMenuItem(value: 'Risky', child: Text('Risky results')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _result = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => setState(() {
            _type = 'All types';
            _result = 'All results';
          }),
          child: const Text('Reset'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context)
                  .pop(_HistoryFilters(type: _type, result: _result)),
          style: FilledButton.styleFrom(backgroundColor: _historyAccent),
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      height: 32,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: _historyMuted,
          side: BorderSide(color: _historyBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: Icon(icon, size: 19),
      ),
    );
  }
}

String _scanTypeLabel(String scanType) {
  switch (scanType.toLowerCase()) {
    case 'url':
      return 'URL Scan';
    case 'email':
      return 'Email Scan';
    case 'message':
    case 'messages':
      return 'Message Scan';
    default:
      return scanType;
  }
}

Color _resultColor(String result) {
  switch (result) {
    case 'Safe':
      return _historyGreen;
    case 'High Risk':
      return _historyRed;
    case 'Medium Risk':
      return const Color(0xFFF97316);
    case 'Low Risk':
      return const Color(0xFFF59E0B);
    default:
      return _historyMuted;
  }
}

BoxDecoration get _historyCardDecoration => BoxDecoration(
  color: AppColors.surface,
  border: Border.fromBorderSide(BorderSide(color: _historyBorder)),
  borderRadius: BorderRadius.circular(10),
  boxShadow: [
    BoxShadow(color: Color(0x080B1F3A), blurRadius: 8, offset: Offset(0, 2)),
  ],
);

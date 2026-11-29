import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../dashboard/widgets/dashboard_sidebar.dart';
import '../dashboard/widgets/dashboard_page_heading.dart';
import '../../widgets/mobile_app_navigation.dart';
import '../../widgets/account_menu_button.dart';

Color get _threatBackground => AppColors.pageBackground;
Color get _threatBorder => AppColors.border;
Color get _threatMuted => AppColors.muted;
const _threatRed = Color(0xFFEF4444);
const _threatAmber = Color(0xFFF59E0B);
const _threatGreen = Color(0xFF10A87A);

class ThreatIntelligenceScreen extends StatelessWidget {
  const ThreatIntelligenceScreen({required this.onNavigate, super.key});

  final ValueChanged<String> onNavigate;

  void _handleNavigation(String section) {
    if (section != 'Threat Intelligence') onNavigate(section);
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
      backgroundColor: _threatBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'Threat Intelligence',
              onSelected: _handleNavigation,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                _ThreatHeader(
                  isWide: true,
                  onHelp: () => _showPlaceholder(context, 'Help & Guide'),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: _buildThreatOverview(context, isWide: true),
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
      backgroundColor: _threatBackground,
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
            onOpenSettings: () => onNavigate('Settings'),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: DashboardSidebar(
            isDrawer: true,
            selectedSection: 'Threat Intelligence',
            onSelected: _handleNavigation,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: _buildThreatOverview(context, isWide: false),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'Threat Intelligence',
        onSelected: _handleNavigation,
      ),
    );
  }

  Widget _buildThreatOverview(BuildContext context, {required bool isWide}) {
    if (isWide) {
      return Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Expanded(child: _GlobalThreatOriginsCard()),
              SizedBox(width: 18),
              Expanded(child: _PersonalRiskCard()),
            ],
          ),
          const SizedBox(height: 18),
          const Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: double.infinity,
              child: _HighRiskDetectionsCard(isWide: true),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ThreatHeader(onHelp: () => _showPlaceholder(context, 'Help & Guide')),
        const SizedBox(height: 18),
        const _GlobalThreatOriginsCard(),
        const SizedBox(height: 16),
        const _PersonalRiskCard(),
        const SizedBox(height: 16),
        const _HighRiskDetectionsCard(isWide: false),
      ],
    );
  }
}

class _ThreatHeader extends StatelessWidget {
  const _ThreatHeader({this.isWide = false, required this.onHelp});

  final bool isWide;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'Threat Intelligence',
      subtitle: 'Global threat landscape and phishing trends.',
      isWide: isWide,
      trailing: isWide
          ? OutlinedButton.icon(
              onPressed: onHelp,
              icon: const Icon(Icons.help_outline_rounded, size: 17),
              label: const Text('Help & Guide'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _threatMuted,
                side: BorderSide(color: _threatBorder),
              ),
            )
          : null,
    );
  }
}

class _GlobalThreatOriginsCard extends StatelessWidget {
  const _GlobalThreatOriginsCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _threatCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Global Threat Origins',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 210,
            decoration: BoxDecoration(
              color: AppColors.subtleSurface,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: _threatBorder),
            ),
            child: const _ThreatMapSimulation(),
          ),
          const SizedBox(height: 12),
          Text(
            'Sample threat activity by region',
            style: textTheme.labelMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _RegionChip(label: 'North America', count: 34),
              _RegionChip(label: 'Europe', count: 29),
              _RegionChip(label: 'Asia-Pacific', count: 27),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            'Static sample data — no live threat feed is connected.',
            style: textTheme.labelSmall?.copyWith(color: _threatMuted),
          ),
        ],
      ),
    );
  }
}

class _ThreatMapSimulation extends StatelessWidget {
  const _ThreatMapSimulation();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(child: CustomPaint(painter: _MapGridPainter())),
        Icon(
          Icons.public_rounded,
          size: 122,
          color: const Color(0xFFDCE4EF).withValues(alpha: 0.8),
        ),
        const Positioned(
          top: 50,
          left: 80,
          child: _MapSignalDot(color: _threatRed),
        ),
        const Positioned(
          top: 82,
          right: 76,
          child: _MapSignalDot(color: _threatAmber),
        ),
        const Positioned(
          bottom: 56,
          left: 158,
          child: _MapSignalDot(color: _threatRed),
        ),
        Positioned(
          bottom: 14,
          child: Text(
            'Live Threat Map Simulation',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: _threatMuted, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _MapSignalDot extends StatelessWidget {
  const _MapSignalDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.3),
            blurRadius: 8,
            spreadRadius: 2,
          ),
        ],
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE8EDF4)
      ..strokeWidth = 1;
    for (var index = 1; index < 5; index++) {
      final y = size.height * index / 5;
      canvas.drawLine(Offset(12, y), Offset(size.width - 12, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _RegionChip extends StatelessWidget {
  const _RegionChip({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _threatBorder),
      ),
      child: Text(
        '$label · $count',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: _threatMuted),
      ),
    );
  }
}

class _PersonalRiskCard extends StatelessWidget {
  const _PersonalRiskCard();

  static const _riskBreakdown = [
    _RiskBreakdown(label: 'URLs', count: 5, color: _threatRed),
    _RiskBreakdown(label: 'Emails', count: 4, color: _threatAmber),
    _RiskBreakdown(label: 'Messages', count: 3, color: Color(0xFFEAB308)),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    const total = 12;

    return Container(
      constraints: const BoxConstraints(minHeight: 350),
      padding: const EdgeInsets.all(20),
      decoration: _threatCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Personal Network Risk',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8EB),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: const Color(0xFFFCE6B5)),
            ),
            child: Column(
              children: [
                Text(
                  'Elevated',
                  style: textTheme.titleLarge?.copyWith(
                    color: const Color(0xFFB45309),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$total sample indicators reviewed',
                  style: textTheme.bodySmall?.copyWith(color: _threatMuted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          for (final item in _riskBreakdown) ...[
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: item.color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    item.label,
                    style: textTheme.bodySmall?.copyWith(color: _threatMuted),
                  ),
                ),
                Text(
                  '${item.count} (${(item.count * 100 / total).round()}%)',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: item.count / total,
                minHeight: 6,
                backgroundColor: const Color(0xFFE8EDF4),
                valueColor: AlwaysStoppedAnimation<Color>(item.color),
              ),
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 8),
          Text(
            'Illustrative summary only. No account or network data is being analyzed.',
            style: textTheme.labelSmall?.copyWith(
              color: _threatMuted,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _RiskBreakdown {
  const _RiskBreakdown({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;
}

class _HighRiskDetectionsCard extends StatelessWidget {
  const _HighRiskDetectionsCard({required this.isWide});

  final bool isWide;

  static const _records = [
    _ThreatRecord(
      indicator: 'https://secure-login.account-check.example/session',
      category: 'Credential phishing',
      type: 'URL',
      risk: 'Critical',
      score: 98,
    ),
    _ThreatRecord(
      indicator: 'http://paypal-security-update.example/verify',
      category: 'Brand impersonation',
      type: 'URL',
      risk: 'High',
      score: 94,
    ),
    _ThreatRecord(
      indicator: 'mailbox-reset.example — password reset notice',
      category: 'Account takeover',
      type: 'Email',
      risk: 'High',
      score: 88,
    ),
    _ThreatRecord(
      indicator: 'https://cdn-update.example/payload.zip',
      category: 'Malware delivery',
      type: 'URL',
      risk: 'Medium',
      score: 72,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _threatCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your High Risk Detections',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  '${_records.length} samples',
                  style: textTheme.labelSmall?.copyWith(
                    color: _threatRed,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (isWide)
            _buildTable()
          else
            for (var index = 0; index < _records.length; index++) ...[
              _ThreatRecordCard(record: _records[index]),
              if (index < _records.length - 1)
                Divider(height: 18, color: _threatBorder),
            ],
          const SizedBox(height: 8),
          Text(
            'All indicators are reserved sample domains and are not live threat reports.',
            style: textTheme.labelSmall?.copyWith(
              color: _threatMuted,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowHeight: 42,
        dataRowMinHeight: 58,
        dataRowMaxHeight: 68,
        horizontalMargin: 8,
        columnSpacing: 20,
        headingTextStyle: TextStyle(
          color: _threatMuted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
        columns: const [
          DataColumn(label: Text('THREAT INDICATOR')),
          DataColumn(label: Text('CATEGORY')),
          DataColumn(label: Text('TYPE')),
          DataColumn(label: Text('RISK LEVEL')),
          DataColumn(label: Text('SCORE')),
        ],
        rows: [
          for (final record in _records)
            DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: 270,
                    child: Text(
                      record.indicator,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.navyBlue,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                DataCell(Text(record.category)),
                DataCell(_ThreatTypeBadge(type: record.type)),
                DataCell(_ThreatRiskBadge(level: record.risk)),
                DataCell(_ThreatScore(score: record.score)),
              ],
            ),
        ],
      ),
    );
  }
}

class _ThreatRecordCard extends StatelessWidget {
  const _ThreatRecordCard({required this.record});

  final _ThreatRecord record;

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
              _ThreatTypeBadge(type: record.type),
              const Spacer(),
              _ThreatRiskBadge(level: record.risk),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            record.indicator,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  record.category,
                  style: textTheme.bodySmall?.copyWith(color: _threatMuted),
                ),
              ),
              _ThreatScore(score: record.score),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThreatTypeBadge extends StatelessWidget {
  const _ThreatTypeBadge({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        type,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: _threatMuted, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ThreatRiskBadge extends StatelessWidget {
  const _ThreatRiskBadge({required this.level});

  final String level;

  @override
  Widget build(BuildContext context) {
    final color = switch (level) {
      'Critical' || 'High' => _threatRed,
      'Medium' => _threatAmber,
      _ => _threatGreen,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        level,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ThreatScore extends StatelessWidget {
  const _ThreatScore({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final color = score >= 85
        ? _threatRed
        : score >= 70
        ? _threatAmber
        : _threatGreen;
    return Text(
      '$score / 100',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: color, fontWeight: FontWeight.w700),
    );
  }
}

class _ThreatRecord {
  const _ThreatRecord({
    required this.indicator,
    required this.category,
    required this.type,
    required this.risk,
    required this.score,
  });

  final String indicator;
  final String category;
  final String type;
  final String risk;
  final int score;
}

BoxDecoration get _threatCardDecoration => BoxDecoration(
  color: AppColors.surface,
  border: Border.fromBorderSide(BorderSide(color: _threatBorder)),
  borderRadius: BorderRadius.circular(10),
  boxShadow: [
    BoxShadow(color: Color(0x080B1F3A), blurRadius: 8, offset: Offset(0, 2)),
  ],
);

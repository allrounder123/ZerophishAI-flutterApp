import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/navigation/app_routes.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/subscription_service.dart';
import '../../../core/theme/app_colors.dart';

const _sidebarAccent = Color(0xFF635BFF);
Color get _sidebarBorder => AppColors.border;
Color get _sidebarMuted => AppColors.muted;

class DashboardSidebar extends StatelessWidget {
  const DashboardSidebar({
    required this.isDrawer,
    required this.selectedSection,
    required this.onSelected,
    this.subscriptionService,
    super.key,
  });

  final bool isDrawer;
  final String selectedSection;
  final ValueChanged<String> onSelected;
  final SubscriptionService? subscriptionService;

  static const _sections = [
    _DashboardSection('Dashboard', Icons.home_rounded),
    _DashboardSection('Email Scan', Icons.search_rounded),
    _DashboardSection('URL Scanner', Icons.link_rounded),
    _DashboardSection('Scan History', Icons.history_rounded),
    _DashboardSection('Threat Intelligence', Icons.gpp_good_outlined),
    _DashboardSection('Reports', Icons.monitor_heart_outlined),
    _DashboardSection('Settings', Icons.settings_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(right: BorderSide(color: _sidebarBorder)),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.only(left: 4, bottom: 30),
              child: DashboardBrand(),
            ),
            for (final section in _sections)
              _SidebarNavigationItem(
                section: section,
                selected: section.label == selectedSection,
                onTap: () {
                  if (isDrawer) Navigator.of(context).pop();
                  onSelected(section.label);
                },
              ),
            const SizedBox(height: 22),
            _CurrentPlanCard(
              subscriptionService: subscriptionService,
              onOpenPlans: () {
                if (isDrawer) Navigator.of(context).pop();
                onSelected('Upgrade Plan');
              },
            ),
            const SizedBox(height: 24),
            Material(
              color: AppColors.surface,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(Icons.help_outline_rounded, color: _sidebarMuted),
                title: Text(
                  'Need Help?',
                  style: textTheme.titleSmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  'Visit our help center',
                  style: textTheme.bodySmall?.copyWith(color: _sidebarMuted),
                ),
                onTap: () {
                  if (isDrawer) Navigator.of(context).pop();
                  onSelected('Help Center');
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrentPlanCard extends StatefulWidget {
  const _CurrentPlanCard({
    required this.subscriptionService,
    required this.onOpenPlans,
  });

  final SubscriptionService? subscriptionService;
  final VoidCallback onOpenPlans;

  @override
  State<_CurrentPlanCard> createState() => _CurrentPlanCardState();
}

class _CurrentPlanCardState extends State<_CurrentPlanCard> {
  late final ApiService? _apiService = widget.subscriptionService == null
      ? ApiService()
      : null;
  late final AuthService? _authService = _apiService == null
      ? null
      : AuthService(apiService: _apiService);
  late final SubscriptionService _subscriptionService =
      widget.subscriptionService ??
      SubscriptionService(apiService: _apiService!, authService: _authService!);

  SubscriptionOverview? _overview;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSubscription());
  }

  @override
  void dispose() {
    _authService?.close();
    super.dispose();
  }

  Future<void> _loadSubscription() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final overview = await _subscriptionService.fetchCurrentSubscription();
      if (mounted) setState(() => _overview = overview);
    } on SubscriptionServiceException catch (error) {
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final overview = _overview;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _sidebarBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            overview == null
                ? 'Subscription'
                : '${overview.currentPlan.name} plan',
            style: textTheme.titleSmall?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          if (_isLoading)
            Text(
              'Loading plan details…',
              style: textTheme.bodySmall?.copyWith(color: _sidebarMuted),
            )
          else if (_error != null)
            Text(
              _error!,
              style: textTheme.bodySmall?.copyWith(color: _sidebarMuted),
            )
          else if (overview != null) ...[
            Text(
              'Your current plan',
              style: textTheme.bodySmall?.copyWith(color: _sidebarMuted),
            ),
            const SizedBox(height: 13),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: (overview.scansUsed / overview.scanLimit).clamp(
                  0.0,
                  1.0,
                ),
                minHeight: 6,
                backgroundColor: AppColors.border,
                valueColor: const AlwaysStoppedAnimation<Color>(_sidebarAccent),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              '${overview.scansUsed} / ${overview.scanLimit} scans used this month',
              style: textTheme.labelSmall?.copyWith(color: _sidebarMuted),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _isLoading
                  ? null
                  : _error != null
                  ? _loadSubscription
                  : widget.onOpenPlans,
              style: FilledButton.styleFrom(
                backgroundColor: _sidebarAccent,
                foregroundColor: AppColors.white,
                minimumSize: const Size.fromHeight(40),
              ),
              child: Text(
                _isLoading
                    ? 'Loading…'
                    : _error == null
                    ? 'View plans'
                    : 'Retry',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardBrand extends StatelessWidget {
  const DashboardBrand({this.compact = false, super.key});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 34 : 40,
          height: compact ? 34 : 40,
          decoration: BoxDecoration(
            color: _sidebarAccent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(
            Icons.shield_rounded,
            color: AppColors.white,
            size: compact ? 21 : 24,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppConstants.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.navyBlue,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (!compact)
                Text(
                  'Neural Threat Analysis',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(color: _sidebarMuted),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DashboardSection {
  const _DashboardSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _SidebarNavigationItem extends StatelessWidget {
  const _SidebarNavigationItem({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final _DashboardSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? AppColors.selectedSurface : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 42,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(
                  section.icon,
                  size: 20,
                  color: selected ? _sidebarAccent : _sidebarMuted,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    section.label,
                    style: textTheme.bodyMedium?.copyWith(
                      color: selected ? _sidebarAccent : AppColors.navyBlue,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

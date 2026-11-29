import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/subscription_service.dart';
import '../../core/theme/app_colors.dart';
import '../dashboard/widgets/dashboard_page_heading.dart';

const _plansAccent = Color(0xFF635BFF);

class UpgradePlanScreen extends StatefulWidget {
  const UpgradePlanScreen({this.subscriptionService, super.key});

  final SubscriptionService? subscriptionService;

  @override
  State<UpgradePlanScreen> createState() => _UpgradePlanScreenState();
}

class _UpgradePlanScreenState extends State<UpgradePlanScreen> {
  late final ApiService? _apiService = widget.subscriptionService == null
      ? ApiService()
      : null;
  late final AuthService? _authService = _apiService == null
      ? null
      : AuthService(apiService: _apiService);
  late final SubscriptionService _subscriptionService =
      widget.subscriptionService ??
      SubscriptionService(apiService: _apiService!, authService: _authService!);

  List<SubscriptionPlan> _plans = const [];
  SubscriptionOverview? _subscription;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPlans());
  }

  @override
  void dispose() {
    _authService?.close();
    super.dispose();
  }

  Future<void> _loadPlans() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _subscriptionService.fetchPlans(),
        _subscriptionService.fetchCurrentSubscription(),
      ]);
      if (!mounted) return;
      setState(() {
        _plans = results[0] as List<SubscriptionPlan>;
        _subscription = results[1] as SubscriptionOverview;
      });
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

  Future<void> _showPlanDetails(SubscriptionPlan plan) async {
    final subscription = _subscription;
    if (subscription == null) return;

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${plan.name} plan details'),
        content: SizedBox(
          width: math.min(MediaQuery.sizeOf(context).width * 0.88, 440.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_priceLabel(plan)} · ${plan.scanLimit} scans per month',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              for (final feature in plan.features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                        color: _plansAccent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(child: Text(feature)),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Payment integration is coming soon. No payment will be '
                'taken, and your current plan will remain '
                '${subscription.currentPlan.name}.',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      appBar: AppBar(
        title: const Text('Plans & billing'),
        centerTitle: true,
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.navyBlue,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _PlanLoadError(message: _error!, onRetry: _loadPlans)
          : _buildPlanContent(context),
    );
  }

  Widget _buildPlanContent(BuildContext context) {
    final subscription = _subscription;
    if (subscription == null || _plans.isEmpty) {
      return _PlanLoadError(
        message: 'The server did not return plan and subscription details.',
        onRetry: _loadPlans,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadPlans,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 1050
              ? 3
              : constraints.maxWidth >= 680
              ? 2
              : 1;
          return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DashboardPageHeading(
                  title: 'Choose a plan for your security scanning needs',
                  subtitle: 'Plan limits and prices are provided by ZeroPhish AI.',
                ),
                const SizedBox(height: 18),
                _CurrentPlanSummary(subscription: subscription),
                const SizedBox(height: 22),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _plans.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 400,
                  ),
                  itemBuilder: (context, index) {
                    final plan = _plans[index];
                    return _PlanCard(
                      plan: plan,
                      isCurrent: plan.id == subscription.currentPlan.id,
                      isUpgrade:
                          plan.monthlyPrice >
                          subscription.currentPlan.monthlyPrice,
                      onSelect: () => _showPlanDetails(plan),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CurrentPlanSummary extends StatelessWidget {
  const _CurrentPlanSummary({required this.subscription});

  final SubscriptionOverview subscription;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final progress = (subscription.scansUsed / subscription.scanLimit)
        .clamp(0.0, 1.0)
        .toDouble();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current plan: ${subscription.currentPlan.name}',
            style: textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: progress,
            minHeight: 7,
            borderRadius: BorderRadius.circular(8),
            color: _plansAccent,
            backgroundColor: AppColors.border,
          ),
          const SizedBox(height: 8),
          Text(
            '${subscription.scansUsed} of ${subscription.scanLimit} scans used '
            'this month · ${subscription.scansRemaining} remaining',
            style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.isCurrent,
    required this.isUpgrade,
    required this.onSelect,
  });

  final SubscriptionPlan plan;
  final bool isCurrent;
  final bool isUpgrade;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(
          color: isCurrent ? _plansAccent : AppColors.border,
          width: isCurrent ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan.name,
                  style: textTheme.titleLarge?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isCurrent)
                const Chip(
                  label: Text('Current'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _priceLabel(plan),
            style: textTheme.headlineSmall?.copyWith(
              color: _plansAccent,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${plan.scanLimit} scans per month',
            style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
          ),
          const Divider(height: 24),
          Expanded(
            child: ListView(
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                for (final feature in plan.features)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_outline_rounded,
                          size: 18,
                          color: _plansAccent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(feature, style: textTheme.bodySmall),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: isCurrent
                ? OutlinedButton(
                    onPressed: null,
                    child: const Text('Current plan'),
                  )
                : FilledButton(
                    onPressed: onSelect,
                    style: FilledButton.styleFrom(
                      backgroundColor: _plansAccent,
                      foregroundColor: AppColors.white,
                    ),
                    child: Text(
                      isUpgrade
                          ? 'Upgrade to ${plan.name}'
                          : 'View ${plan.name} plan',
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _PlanLoadError extends StatelessWidget {
  const _PlanLoadError({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

String _priceLabel(SubscriptionPlan plan) {
  if (plan.monthlyPrice == 0) return 'Free';
  final currencyPrefix = plan.currency == 'USD' ? '\$' : '${plan.currency} ';
  return '$currencyPrefix${plan.monthlyPrice.toStringAsFixed(2)} / month';
}

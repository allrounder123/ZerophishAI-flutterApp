import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';

class AuthPageLayout extends StatelessWidget {
  const AuthPageLayout({
    required this.title,
    required this.subtitle,
    required this.form,
    required this.footer,
    required this.isRegistration,
    required this.onGoogleSignIn,
    required this.onGitHubSignIn,
    required this.isBusy,
    this.autofillContextAction = AutofillContextAction.cancel,
    this.loadingSocialProvider,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget form;
  final Widget footer;
  final bool isRegistration;
  final VoidCallback onGoogleSignIn;
  final VoidCallback onGitHubSignIn;
  final bool isBusy;
  final AutofillContextAction autofillContextAction;
  final OAuthProvider? loadingSocialProvider;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.pageBackground,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 900) {
              return _buildWideLayout(context);
            }
            return _buildMobileLayout(context);
          },
        ),
      ),
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    return Row(
      children: [
        Expanded(flex: 5, child: _buildBrandPanel(context, compact: false)),
        Expanded(
          flex: 6,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 470),
                child: _buildAuthCard(context, compact: false),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildBrandPanel(context, compact: true),
              const SizedBox(height: 18),
              _buildAuthCard(context, compact: true),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrandPanel(BuildContext context, {required bool compact}) {
    final textTheme = Theme.of(context).textTheme;
    final isDark =
        !isRegistration || Theme.of(context).brightness == Brightness.dark;

    if (!compact) {
      return Container(
        color: isDark ? const Color(0xFF05070B) : AppColors.white,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final panelPadding = const EdgeInsets.all(48);
            final minHeight = constraints.maxHeight - panelPadding.vertical;

            return SingleChildScrollView(
              padding: panelPadding,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: minHeight > 0 ? minHeight : 0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildBrandLockup(textTheme, isDark: isDark),
                    const SizedBox(height: 44),
                    _buildBrandStory(textTheme, compact: false, isDark: isDark),
                    const SizedBox(height: 44),
                    Text(
                      '© 2026 ZeroPhish AI. Stay safe online.',
                      style: textTheme.labelSmall?.copyWith(
                        color: isDark
                            ? const Color(0xFF8DA0BA)
                            : const Color(0xFF8290A5),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF05070B) : AppColors.white,
        borderRadius: BorderRadius.circular(22),
        border: isDark ? null : Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBrandLockup(textTheme, isDark: isDark),
          const SizedBox(height: 20),
          if (isRegistration) ...[
            const Center(child: _ShieldIllustration(size: 112)),
            const SizedBox(height: 12),
          ],
          _buildBrandStory(textTheme, compact: true, isDark: isDark),
        ],
      ),
    );
  }

  Widget _buildBrandLockup(TextTheme textTheme, {required bool isDark}) {
    final foreground = isDark ? AppColors.white : AppColors.navyBlue;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.electricBlue,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.shield_rounded,
            color: AppColors.white,
            size: 23,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppConstants.appName,
              style: textTheme.titleMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              'Neural Threat Analysis',
              style: textTheme.labelSmall?.copyWith(
                color: isDark
                    ? const Color(0xFF8DA0BA)
                    : const Color(0xFF8290A5),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildBrandStory(
    TextTheme textTheme, {
    required bool compact,
    required bool isDark,
  }) {
    final foreground = isDark ? AppColors.white : AppColors.navyBlue;
    final titleStyle =
        (compact ? textTheme.headlineSmall : textTheme.headlineMedium)
            ?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.5,
            );
    final features = isRegistration
        ? const [
            _AuthFeature(
              icon: Icons.bolt_rounded,
              title: 'Instant Results',
              description: 'Scan links and emails in seconds.',
              color: Color(0xFF3B82F6),
            ),
            _AuthFeature(
              icon: Icons.shield_outlined,
              title: 'Always Learning',
              description: 'Stay ahead of new phishing threats.',
              color: Color(0xFF8B5CF6),
            ),
            _AuthFeature(
              icon: Icons.people_outline_rounded,
              title: 'Trusted by Thousands',
              description: 'Protection for people and teams.',
              color: Color(0xFF10B981),
            ),
          ]
        : const [
            _AuthFeature(
              icon: Icons.schedule_rounded,
              title: 'Real-time Detection',
              description: 'Instant analysis of links and messages.',
              color: Color(0xFF60A5FA),
            ),
            _AuthFeature(
              icon: Icons.pie_chart_outline_rounded,
              title: 'Smart Risk Scoring',
              description: 'Understand what makes a link risky.',
              color: Color(0xFFA78BFA),
            ),
            _AuthFeature(
              icon: Icons.lock_outline_rounded,
              title: 'Your Privacy Matters',
              description: 'Your scans stay private.',
              color: Color(0xFF34D399),
            ),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isDark)
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Stay one step ahead\nof ', style: titleStyle),
                TextSpan(
                  text: 'phishing threats.',
                  style: titleStyle?.copyWith(color: AppColors.electricBlue),
                ),
              ],
            ),
          )
        else
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Smarter ', style: titleStyle),
                TextSpan(
                  text: 'protection',
                  style: titleStyle?.copyWith(color: AppColors.electricBlue),
                ),
                TextSpan(text: '\nstarts here.', style: titleStyle),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Text(
          isRegistration
              ? 'Create your account and start scanning for phishing threats in seconds.'
              : 'AI-powered protection that analyzes links, emails, and messages to keep you safe online.',
          style: textTheme.bodyLarge?.copyWith(
            color: isDark ? const Color(0xFFB4C0D0) : const Color(0xFF64748B),
            height: 1.55,
          ),
        ),
        SizedBox(height: compact ? 20 : 32),
        for (var index = 0; index < features.length; index++) ...[
          _AuthFeatureRow(feature: features[index], isDark: isDark),
          if (index < features.length - 1) SizedBox(height: compact ? 12 : 20),
        ],
      ],
    );
  }

  Widget _buildAuthCard(BuildContext context, {required bool compact}) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: EdgeInsets.all(compact ? 22 : 34),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyBlue.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.headlineSmall?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 26),
          AutofillGroup(onDisposeAction: autofillContextAction, child: form),
          const SizedBox(height: 22),
          _buildSocialActions(context, textTheme),
          const SizedBox(height: 18),
          footer,
        ],
      ),
    );
  }

  Widget _buildSocialActions(BuildContext context, TextTheme textTheme) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: AppColors.border)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'or continue with',
                style: textTheme.bodySmall?.copyWith(color: AppColors.muted),
              ),
            ),
            Expanded(child: Divider(color: AppColors.border)),
          ],
        ),
        const SizedBox(height: 16),
        _socialButton(
          provider: OAuthProvider.google,
          onPressed: onGoogleSignIn,
          icon: const FaIcon(
            FontAwesomeIcons.google,
            color: Color(0xFF4285F4),
            size: 19,
          ),
        ),
        const SizedBox(height: 10),
        _socialButton(
          provider: OAuthProvider.github,
          onPressed: onGitHubSignIn,
          icon: const FaIcon(
            FontAwesomeIcons.github,
            color: Color(0xFF24292F),
            size: 20,
          ),
        ),
      ],
    );
  }

  Widget _socialButton({
    required OAuthProvider provider,
    required VoidCallback onPressed,
    required Widget icon,
  }) {
    final isLoading = loadingSocialProvider == provider;
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: OutlinedButton.icon(
        onPressed: isBusy ? null : onPressed,
        icon: isLoading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : icon,
        label: Text('Continue with ${provider.displayName}'),
      ),
    );
  }
}

class _ShieldIllustration extends StatelessWidget {
  const _ShieldIllustration({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size * 0.92,
            height: size * 0.92,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFD8E1F0)),
            ),
          ),
          Container(
            width: size * 0.72,
            height: size * 0.72,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * 0.22),
              gradient: const LinearGradient(
                colors: [Color(0xFF60A5FA), Color(0xFF2457D6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.electricBlue.withValues(alpha: 0.22),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Icon(
              Icons.verified_user_rounded,
              color: AppColors.white,
              size: size * 0.42,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthFeature {
  const _AuthFeature({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color color;
}

class _AuthFeatureRow extends StatelessWidget {
  const _AuthFeatureRow({required this.feature, required this.isDark});

  final _AuthFeature feature;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: feature.color.withValues(alpha: isDark ? 0.15 : 0.1),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(feature.icon, color: feature.color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                feature.title,
                style: textTheme.titleSmall?.copyWith(
                  color: isDark ? AppColors.white : AppColors.navyBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                feature.description,
                style: textTheme.bodySmall?.copyWith(
                  color: isDark
                      ? const Color(0xFF9CAFC6)
                      : const Color(0xFF64748B),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

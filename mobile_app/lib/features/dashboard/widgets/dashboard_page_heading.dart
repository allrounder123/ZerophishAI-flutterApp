import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class DashboardPageHeading extends StatelessWidget {
  const DashboardPageHeading({
    required this.title,
    required this.subtitle,
    this.isWide = false,
    this.trailing,
    super.key,
  });

  final String title;
  final String subtitle;
  final bool isWide;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        isWide ? 28 : 0,
        isWide ? 16 : 0,
        isWide ? 28 : 0,
        0,
      ),
      child: Row(
        children: [
          if (trailing != null) const SizedBox(width: 132),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall?.copyWith(
                        color: AppColors.navyBlue,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppColors.muted,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (trailing != null)
            SizedBox(
              width: 132,
              child: Align(
                alignment: Alignment.centerRight,
                child: trailing,
              ),
            ),
        ],
      ),
    );
  }
}

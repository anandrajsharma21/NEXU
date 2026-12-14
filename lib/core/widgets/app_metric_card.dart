import 'package:flutter/material.dart';

import '../theme/app_theme_context.dart';
import 'app_card.dart';

class AppMetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color? accentColor;
  final String? trend;
  final bool isPositive;
  final bool hideValue;
  final VoidCallback? onTap;

  const AppMetricCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.accentColor,
    this.trend,
    this.isPositive = true,
    this.hideValue = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = accentColor ?? context.primary;

    final trendColor = isPositive
        ? context.isDark
              ? const Color(0xFF6EE7B7)
              : const Color(0xFF047857)
        : context.colors.error;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: accent, size: 23),
              ),
              const Spacer(),
              if (onTap != null)
                Icon(
                  Icons.north_east_rounded,
                  size: 18,
                  color: context.secondaryText,
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: context.typography.bodySmall?.copyWith(
              color: context.secondaryText,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hideValue ? '••••••' : value,
            style: context.typography.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
            ),
          ),
          if (trend != null && !hideValue) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 5,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  isPositive
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  size: 17,
                  color: trendColor,
                ),
                Text(
                  trend!,
                  style: context.typography.bodySmall?.copyWith(
                    color: trendColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

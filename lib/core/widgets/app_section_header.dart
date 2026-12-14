import 'package:flutter/material.dart';

import '../theme/app_theme_context.dart';

class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final heading = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.typography.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 5),
                Text(
                  subtitle!,
                  style: context.typography.bodySmall?.copyWith(
                    color: context.secondaryText,
                  ),
                ),
              ],
            ],
    );
    if (actionLabel == null || onAction == null) {
      return heading;
    }
    return LayoutBuilder(builder: (context, constraints) {
      final action = TextButton(onPressed: onAction, child: Text(actionLabel!));
      if (constraints.maxWidth < 360 || MediaQuery.textScalerOf(context).scale(16) > 20) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [heading, action]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: heading), const SizedBox(width: 8),
        Flexible(child: action),
      ]);
    });
  }
}

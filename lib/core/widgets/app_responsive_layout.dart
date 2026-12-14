import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

class AppPage extends StatelessWidget {
  const AppPage({super.key, required this.slivers, this.maxWidth = 1120});

  final List<Widget> slivers;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final inset = constraints.maxWidth < AppSpacing.tabletBreakpoint
              ? AppSpacing.lg
              : AppSpacing.xl;
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: CustomScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.all(inset),
                    sliver: SliverMainAxisGroup(slivers: slivers),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class AppFormLayout extends StatelessWidget {
  const AppFormLayout({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = AppSpacing.md;
        final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final minColumnWidth = 248 * textScale.clamp(1.0, 2.0);
        final width = constraints.maxWidth;
        final fieldWidth = width >= minColumnWidth * 2 + spacing
            ? (width - spacing) / 2
            : width;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: fieldWidth, child: child),
          ],
        );
      },
    );
  }
}

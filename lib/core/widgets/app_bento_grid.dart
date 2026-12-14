import 'package:flutter/material.dart';

class AppBentoGrid extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final int mobileColumns;
  final int tabletColumns;
  final int desktopColumns;

  const AppBentoGrid({
    super.key,
    required this.children,
    this.spacing = 12,
    this.mobileColumns = 2,
    this.tabletColumns = 3,
    this.desktopColumns = 4,
  }) : assert(mobileColumns > 0),
       assert(tabletColumns > 0),
       assert(desktopColumns > 0),
       assert(spacing >= 0);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        int columns;

        if (width >= 1024) {
          columns = desktopColumns;
        } else if (width >= 600) {
          columns = tabletColumns;
        } else if (width >= 340) {
          columns = mobileColumns;
        } else {
          columns = 1;
        }

        final minWidth = 150.0 * (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(1.0, 2.0);
        while (columns > 1 && (width - spacing * (columns - 1)) / columns < minWidth) {
          columns--;
        }
        final itemWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: children.map((child) {
            return SizedBox(width: itemWidth, child: child);
          }).toList(),
        );
      },
    );
  }
}

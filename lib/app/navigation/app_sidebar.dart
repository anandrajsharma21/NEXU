import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/app_strings.dart';
import '../../core/theme/app_theme_context.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/app_logo.dart';

import '../router/app_routes.dart';
import 'navigation_destination.dart';

class AppSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool expanded;

  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    this.expanded = true,
  });

  @override
  Widget build(BuildContext context) {
    final destinations = NexuNavigationDestination.destinations;
    final strings = AppStrings.of(context);

    return Container(
      width: expanded ? 240 : 80,

      decoration: BoxDecoration(
        color: context.colors.surface,

        border: BorderDirectional(
          end: BorderSide(color: context.colors.outlineVariant),
        ),
      ),

      child: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const SizedBox(height: AppSpacing.xl),

            Padding(
              padding: const EdgeInsets.all(12),

              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,

                children: [
                  const AppLogo(size: 42, showShadow: false),

                  if (expanded) ...[
                    const SizedBox(width: 12),

                    Flexible(
                      child: Text(
                        'nexu.',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.typography.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: AppSpacing.lg),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (expanded)
                    Padding(
                      padding: const EdgeInsets.all(12),

                      child: Text(
                        strings.text(AppText.workspace),

                        style: context.typography.labelSmall?.copyWith(
                          color: context.secondaryText,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),

                  ...List.generate(destinations.length, (index) {
                    final item = destinations[index];

                    return _SidebarItem(
                      label: strings.text(item.label),

                      icon: selectedIndex == index
                          ? item.selectedIcon
                          : item.icon,

                      selected: selectedIndex == index,

                      expanded: expanded,

                      onTap: () {
                        onDestinationSelected(index);
                      },
                    );
                  }),
                ],
              ),
            ),

            const Divider(),

            Padding(
              padding: const EdgeInsets.all(10),

              child: _SidebarItem(
                label: strings.text(AppText.appearance),

                icon: Icons.palette_outlined,

                selected: false,

                expanded: expanded,

                onTap: () {
                  context.push(AppRoutes.appearance);
                },
              ),
            ),

            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.primary : context.secondaryText;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),

      child: Tooltip(
        message: label,

        child: Material(
          color: selected
              ? context.primary.withValues(alpha: 0.10)
              : Colors.transparent,

          borderRadius: BorderRadius.circular(16),

          child: InkWell(
            onTap: onTap,

            borderRadius: BorderRadius.circular(16),

            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),

              child: Row(
                mainAxisAlignment: expanded
                    ? MainAxisAlignment.start
                    : MainAxisAlignment.center,

                children: [
                  Icon(icon, color: color, size: 24),

                  if (expanded) ...[
                    const SizedBox(width: 14),

                    Expanded(
                      child: Text(
                        label,

                        style: TextStyle(
                          color: color,

                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

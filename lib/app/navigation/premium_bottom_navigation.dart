import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_strings.dart';
import '../../core/providers/appearance_provider.dart';
import '../../core/theme/app_design_style.dart';
import '../../core/theme/app_theme_context.dart';

import 'navigation_destination.dart';

class PremiumBottomNavigation extends ConsumerWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const PremiumBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);

    final style = appearance.designStyle;

    final destinations = NexuNavigationDestination.destinations;

    final radius = switch (style) {
      AppDesignStyle.luxury => 28.0,
      AppDesignStyle.minimal => 100.0,
      AppDesignStyle.modern => 22.0,
    };

    return SafeArea(
      top: false,

      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),

        child: Container(
          decoration: BoxDecoration(
            color: context.colors.surface,

            borderRadius: BorderRadius.circular(radius),

            border: Border.all(color: context.colors.outlineVariant),

            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: context.isDark ? 0.25 : 0.08,
                ),

                blurRadius: 24,

                offset: const Offset(0, 8),
              ),
            ],
          ),

          child: Material(
            color: Colors.transparent,

            borderRadius: BorderRadius.circular(radius),

            clipBehavior: Clip.antiAlias,

            child: Padding(
              padding: const EdgeInsets.all(5),

              child: Row(
                children: List.generate(destinations.length, (index) {
                  final destination = destinations[index];
                  final label = AppStrings.of(context).text(destination.label);

                  final selected = selectedIndex == index;

                  return Expanded(
                    child: Semantics(
                      selected: selected,
                      button: true,
                      label: label,

                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),

                        onTap: () {
                          HapticFeedback.selectionClick();

                          onDestinationSelected(index);
                        },

                        child: AnimatedContainer(
                          duration: context.reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 220),

                          curve: Curves.easeOutCubic,

                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 2,
                          ),

                          decoration: BoxDecoration(
                            color: selected
                                ? context.primary.withValues(alpha: 0.10)
                                : Colors.transparent,

                            borderRadius: BorderRadius.circular(20),
                          ),

                          child: Column(
                            mainAxisSize: MainAxisSize.min,

                            children: [
                              Icon(
                                selected
                                    ? destination.selectedIcon
                                    : destination.icon,

                                size: 24,

                                color: selected
                                    ? context.primary
                                    : context.secondaryText,
                              ),

                              const SizedBox(height: 5),

                              Text(
                                label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,

                                style: TextStyle(
                                  fontSize: 10,

                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,

                                  color: selected
                                      ? context.primary
                                      : context.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

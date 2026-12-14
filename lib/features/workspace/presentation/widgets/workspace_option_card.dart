import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorkspaceOptionCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final String? badge;
  final VoidCallback? onTap;

  const WorkspaceOptionCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    this.selected = false,
    this.enabled = true,
    this.badge,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final BorderRadius radius = theme.cardTheme.shape is RoundedRectangleBorder
        ? (theme.cardTheme.shape as RoundedRectangleBorder).borderRadius
              .resolve(Directionality.of(context))
        : BorderRadius.circular(24);

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      button: true,
      enabled: enabled && onTap != null,
      selected: selected,
      child: Opacity(
        opacity: enabled ? 1 : 0.65,
        child: AnimatedContainer(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: 0.06)
                : colors.surface,
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? colors.primary
                  : colors.outline.withValues(alpha: 0.20),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: enabled ? onTap : null,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Icon(icon, color: colors.primary, size: 25),
                        ),

                        const Spacer(),

                        if (badge != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: colors.onSurface.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: Text(
                              badge!,
                              style: theme.textTheme.labelSmall,
                            ),
                          )
                        else
                          Icon(
                            selected
                                ? LucideIcons.checkCircle2
                                : LucideIcons.arrowUpRight,
                            color: selected
                                ? colors.primary
                                : colors.onSurfaceVariant,
                            size: 21,
                          ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

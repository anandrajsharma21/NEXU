import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';

import '../../../core/providers/appearance_provider.dart';
import '../../../core/theme/app_design_style.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/widgets/app_widgets.dart';

class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key});

  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  bool _saving = false;

  Future<void> _update(Future<void> Function() action) async {
    if (_saving) return;

    setState(() => _saving = true);

    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint('Appearance update failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (mounted) {
        AppSnackbar.error(context, 'Unable to save appearance preferences.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final appearance = ref.watch(appearanceProvider);
    final controller = ref.read(appearanceProvider.notifier);

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.of(context).text(AppText.appearance)),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text('Make it yours.', style: theme.textTheme.headlineLarge),

                const SizedBox(height: 8),

                Text(
                  'Choose a design that matches your '
                  'business and personality.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 32),

                Text(
                  'DESIGN STYLE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 2,
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 16),

                ...AppDesignStyle.values.map(
                  (style) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: _DesignStyleCard(
                      style: style,
                      selected: appearance.designStyle == style,
                      onTap: _saving
                          ? null
                          : () =>
                                _update(() => controller.setDesignStyle(style)),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                Text(
                  'THEME MODE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 2,
                    color: colors.onSurfaceVariant,
                  ),
                ),

                const SizedBox(height: 16),

                Row(
                  children: [
                    _buildMode(
                      context,
                      mode: ThemeMode.light,
                      icon: Icons.light_mode_outlined,
                      label: 'Light',
                      selected: appearance.themeMode,
                      onTap: () => _update(
                        () => controller.setThemeMode(ThemeMode.light),
                      ),
                    ),

                    const SizedBox(width: 10),

                    _buildMode(
                      context,
                      mode: ThemeMode.dark,
                      icon: Icons.dark_mode_outlined,
                      label: 'Dark',
                      selected: appearance.themeMode,
                      onTap: () => _update(
                        () => controller.setThemeMode(ThemeMode.dark),
                      ),
                    ),

                    const SizedBox(width: 10),

                    _buildMode(
                      context,
                      mode: ThemeMode.system,
                      icon: Icons.settings_brightness,
                      label: 'System',
                      selected: appearance.themeMode,
                      onTap: () => _update(
                        () => controller.setThemeMode(ThemeMode.system),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                AppButton(
                  label: 'Reset to default',
                  type: AppButtonType.outlined,
                  icon: Icons.restart_alt_rounded,
                  onPressed: _saving
                      ? null
                      : () => _update(controller.resetAppearance),
                ),

                const SizedBox(height: 20),

                Text(
                  'Your preferences are saved automatically.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMode(
    BuildContext context, {
    required ThemeMode mode,
    required IconData icon,
    required String label,
    required ThemeMode selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = mode == selected;

    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          color: active
              ? colors.primary.withValues(alpha: 0.08)
              : colors.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: _saving ? null : onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: active ? colors.primary : colors.outline,
                  width: active ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    icon,
                    size: 28,
                    color: active ? colors.primary : colors.onSurfaceVariant,
                  ),
                  const SizedBox(height: 10),
                  Text(label, style: theme.textTheme.labelMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DesignStyleCard extends StatelessWidget {
  final AppDesignStyle style;
  final bool selected;
  final VoidCallback? onTap;

  const _DesignStyleCard({
    required this.style,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final palette = AppPalette.resolve(
      style,
      style == AppDesignStyle.luxury ? Brightness.dark : Brightness.light,
    );

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected ? colors.primary : colors.outline,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                _ThemePreview(palette: palette),

                const SizedBox(width: 16),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(style.title, style: theme.textTheme.titleSmall),

                      const SizedBox(height: 6),

                      Text(
                        style.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children:
                            [
                                  palette.background,
                                  palette.surface,
                                  palette.primary,
                                  palette.secondary,
                                ]
                                .map(
                                  (color) => Container(
                                    width: 18,
                                    height: 18,
                                    decoration: BoxDecoration(
                                      color: color,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: colors.outline),
                                    ),
                                  ),
                                )
                                .toList(),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked,
                  color: selected ? colors.primary : colors.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemePreview extends StatelessWidget {
  final AppPalette palette;

  const _ThemePreview({required this.palette});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 100,
        height: 120,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.widgets_outlined, size: 18, color: palette.textPrimary),

            const SizedBox(height: 8),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 8,
                    width: 40,
                    decoration: BoxDecoration(
                      color: palette.textSecondary,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),

                  const SizedBox(height: 6),

                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(
                      6,
                      (index) => Expanded(
                        child: Container(
                          height: 5 + index * 3.0,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: palette.primary.withValues(
                              alpha: 0.4 + index * 0.12,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const Spacer(),

            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

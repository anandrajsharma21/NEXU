import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme_context.dart';

enum AppButtonType { primary, secondary, outlined, text, danger, gradient }

class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonType type;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isLoading;
  final bool isFullWidth;
  final double height;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.type = AppButtonType.primary,
    this.icon,
    this.trailingIcon,
    this.isLoading = false,
    this.isFullWidth = true,
    this.height = 56,
  });

  VoidCallback? get _action {
    if (isLoading || onPressed == null) {
      return null;
    }

    return () {
      HapticFeedback.selectionClick();
      onPressed?.call();
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final child = AnimatedSwitcher(
      duration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      child: isLoading
          ? Semantics(
              label: 'Loading',
              child: const SizedBox(
                key: ValueKey('loading'),
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: null),
              ),
            )
          : Row(
              key: const ValueKey('content'),
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20),
                  const SizedBox(width: 10),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
                if (trailingIcon != null) ...[
                  const SizedBox(width: 10),
                  Icon(trailingIcon, size: 20),
                ],
              ],
            ),
    );

    Widget button;

    switch (type) {
      case AppButtonType.primary:
        button = FilledButton(onPressed: _action, child: child);

      case AppButtonType.secondary:
        button = FilledButton.tonal(onPressed: _action, child: child);

      case AppButtonType.outlined:
        button = OutlinedButton(onPressed: _action, child: child);

      case AppButtonType.text:
        button = TextButton(onPressed: _action, child: child);

      case AppButtonType.danger:
        button = FilledButton(
          onPressed: _action,
          style: FilledButton.styleFrom(
            backgroundColor: colors.error,
            foregroundColor: colors.onError,
          ),
          child: child,
        );

      case AppButtonType.gradient:
        button = _buildGradientButton(context, child);
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: height,
        minWidth: isFullWidth ? double.infinity : 0,
      ),
      child: button,
    );
  }

  Widget _buildGradientButton(BuildContext context, Widget child) {
    final colors = context.colors;

    final enabled = _action != null;

    final shape = context.theme.filledButtonTheme.style?.shape?.resolve(
      <WidgetState>{},
    );

    final radius = shape is RoundedRectangleBorder
        ? shape.borderRadius.resolve(Directionality.of(context))
        : BorderRadius.circular(20);

    final isNeutral =
        colors.primary.r == colors.primary.g &&
        colors.primary.g == colors.primary.b;

    final gradientColors = isNeutral
        ? [colors.primary, colors.primary]
        : [const Color(0xFF5145E5), const Color(0xFF4338CA)];

    final foreground = isNeutral ? colors.onPrimary : Colors.white;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: enabled ? null : colors.outline,
        gradient: enabled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              )
            : null,
        borderRadius: radius,
        boxShadow: enabled && !isNeutral
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: 0.18),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: FilledButton(
        onPressed: _action,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: foreground,
          disabledForegroundColor: colors.onSurfaceVariant,
          shadowColor: Colors.transparent,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
        child: child,
      ),
    );
  }
}

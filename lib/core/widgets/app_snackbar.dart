import 'package:flutter/material.dart';

enum AppSnackbarType { success, error, warning, info }

class AppSnackbar {
  AppSnackbar._();

  static void show(
    BuildContext context,
    String message, {
    AppSnackbarType type = AppSnackbarType.info,
    Duration duration = const Duration(seconds: 3),
  }) {
    final Color color;
    final IconData icon;

    switch (type) {
      case AppSnackbarType.success:
        color = const Color(0xFF047857);
        icon = Icons.check_circle_outline;
        break;

      case AppSnackbarType.error:
        color = const Color(0xFFB91C1C);
        icon = Icons.error_outline;
        break;

      case AppSnackbarType.warning:
        color = const Color(0xFF92400E);
        icon = Icons.warning_amber_rounded;
        break;

      case AppSnackbarType.info:
        color = const Color(0xFF1D4ED8);
        icon = Icons.info_outline;
        break;
    }

    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        backgroundColor: color,
        duration: duration,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void success(BuildContext context, String message) {
    show(context, message, type: AppSnackbarType.success);
  }

  static void error(BuildContext context, String message) {
    show(context, message, type: AppSnackbarType.error);
  }

  static void warning(BuildContext context, String message) {
    show(context, message, type: AppSnackbarType.warning);
  }

  static void info(BuildContext context, String message) {
    show(context, message, type: AppSnackbarType.info);
  }
}

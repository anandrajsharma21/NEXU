import 'package:flutter/material.dart';

class AppLoading extends StatelessWidget {
  final String? message;
  final double size;
  final bool fullScreen;

  const AppLoading({
    super.key,
    this.message,
    this.size = 40,
    this.fullScreen = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final content = Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: theme.colorScheme.primary,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 20),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ],
        ),
      ),
    );

    if (fullScreen) {
      return Scaffold(body: content);
    }

    return content;
  }
}

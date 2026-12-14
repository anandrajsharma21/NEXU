import 'package:flutter/material.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final bool showShadow;
  final bool monochrome;
  final bool showBackground;
  final Color? foregroundColor;

  const AppLogo({
    super.key,
    this.size = 100,
    this.showShadow = true,
    this.monochrome = false,
    this.showBackground = true,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final isDark = theme.brightness == Brightness.dark;

    final foreground =
        foregroundColor ?? (showBackground ? Colors.white : colors.primary);

    return Semantics(
      label: 'NEXU logo',
      image: true,
      child: Container(
        width: size,
        height: size,

        decoration: BoxDecoration(
          color: showBackground && monochrome ? colors.primary : null,

          gradient: showBackground && !monochrome
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF818CF8),
                    Color(0xFF5145E5),
                    Color(0xFF312E81),
                  ],
                )
              : null,

          borderRadius: BorderRadius.circular(size * 0.28),

          border: showBackground
              ? Border.all(color: Colors.white.withValues(alpha: 0.15))
              : null,

          boxShadow: showShadow
              ? [
                  BoxShadow(
                    color: colors.primary.withValues(
                      alpha: isDark ? 0.28 : 0.18,
                    ),
                    blurRadius: size * 0.35,
                    spreadRadius: size * 0.02,
                    offset: Offset(0, size * 0.10),
                  ),
                ]
              : null,
        ),

        child: CustomPaint(
          painter: _NexuLogoPainter(
            foreground: foreground,
            monochrome: monochrome,
            showBackground: showBackground,
          ),
        ),
      ),
    );
  }
}

class _NexuLogoPainter extends CustomPainter {
  final Color foreground;
  final bool monochrome;
  final bool showBackground;

  const _NexuLogoPainter({
    required this.foreground,
    required this.monochrome,
    required this.showBackground,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(w * 0.22, h * 0.78)
      ..lineTo(w * 0.22, h * 0.22)
      ..lineTo(w * 0.36, h * 0.22)
      ..lineTo(w * 0.64, h * 0.59)
      ..lineTo(w * 0.64, h * 0.22)
      ..lineTo(w * 0.78, h * 0.22)
      ..lineTo(w * 0.78, h * 0.78)
      ..lineTo(w * 0.64, h * 0.78)
      ..lineTo(w * 0.36, h * 0.41)
      ..lineTo(w * 0.36, h * 0.78)
      ..close();

    final paint = Paint()
      ..isAntiAlias = true
      ..color = foreground;

    if (!monochrome && !showBackground) {
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          foreground,
          foreground.withValues(alpha: 0.85),
          const Color(0xFF818CF8),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    }

    canvas.drawPath(path, paint);

    if (!monochrome) {
      final highlight = Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = w * 0.012
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(
        Offset(w * 0.23, h * 0.23),
        Offset(w * 0.35, h * 0.23),
        highlight,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NexuLogoPainter oldDelegate) {
    return oldDelegate.foreground != foreground ||
        oldDelegate.monochrome != monochrome ||
        oldDelegate.showBackground != showBackground;
  }
}

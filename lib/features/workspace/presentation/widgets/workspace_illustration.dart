import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorkspaceIllustration extends StatelessWidget {
  const WorkspaceIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return SizedBox(
      width: 320,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 210,
            height: 210,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: 0.05),
            ),
          ),

          Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: 0.08),
              border: Border.all(color: colors.primary.withValues(alpha: 0.10)),
            ),
          ),

          Transform.rotate(
            angle: -0.08,
            child: Container(
              width: 116,
              height: 150,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.primary, colors.secondary],
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: colors.primary.withValues(alpha: 0.30),
                    blurRadius: 32,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: CustomPaint(
                painter: _BuildingPainter(color: colors.onPrimary),
              ),
            ),
          ),

          Positioned(
            left: 25,
            bottom: 25,
            child: _FloatingIcon(
              icon: LucideIcons.trendingUp,
              color: const Color(0xFF10B981),
              rotation: -0.12,
            ),
          ),

          Positioned(
            right: 25,
            top: 22,
            child: _FloatingIcon(
              icon: LucideIcons.shieldCheck,
              color: colors.primary,
              rotation: 0.12,
            ),
          ),

          Positioned(
            right: 40,
            bottom: 18,
            child: _FloatingIcon(
              icon: LucideIcons.wallet,
              color: colors.secondary,
              rotation: 0.08,
              size: 48,
            ),
          ),

          Positioned(
            left: 48,
            top: 20,
            child: Icon(LucideIcons.sparkles, size: 24, color: colors.primary),
          ),
        ],
      ),
    );
  }
}

class _FloatingIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double rotation;
  final double size;

  const _FloatingIcon({
    required this.icon,
    required this.color,
    required this.rotation,
    this.size = 58,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Transform.rotate(
      angle: rotation,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: colors.outline.withValues(alpha: 0.20)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Icon(icon, color: color, size: 26),
      ),
    );
  }
}

class _BuildingPainter extends CustomPainter {
  final Color color;

  const _BuildingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.80);

    final windowWidth = size.width / 4.5;
    final windowHeight = size.height / 6.5;

    for (int row = 0; row < 3; row++) {
      for (int column = 0; column < 3; column++) {
        final x = column * (windowWidth + 7);
        final y = row * (windowHeight + 8);

        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, windowWidth, windowHeight),
            const Radius.circular(4),
          ),
          paint,
        );
      }
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.35,
          size.height * 0.80,
          size.width * 0.30,
          size.height * 0.20,
        ),
        const Radius.circular(4),
      ),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _BuildingPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

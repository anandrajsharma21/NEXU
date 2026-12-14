import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

class AppSkeleton extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const AppSkeleton({
    super.key,
    this.width = double.infinity,
    this.height = 20,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final baseColor = isDark
        ? const Color(0xFF293548)
        : const Color(0xFFE2E8F0);

    final highlightColor = isDark
        ? const Color(0xFF475569)
        : const Color(0xFFF8FAFC);

    final skeleton = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );

    if (MediaQuery.of(context).disableAnimations) {
      return skeleton;
    }

    return skeleton
        .animate(onPlay: (controller) => controller.repeat())
        .shimmer(
          duration: const Duration(milliseconds: 1500),
          color: highlightColor,
        );
  }
}

class AppListSkeleton extends StatelessWidget {
  final int itemCount;

  const AppListSkeleton({super.key, this.itemCount = 5});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        itemCount,
        (index) => const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              AppSkeleton(width: 48, height: 48, borderRadius: 14),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppSkeleton(height: 14),
                    SizedBox(height: 8),
                    AppSkeleton(width: 120, height: 10),
                  ],
                ),
              ),
              SizedBox(width: 16),
              AppSkeleton(width: 60, height: 18),
            ],
          ),
        ),
      ),
    );
  }
}

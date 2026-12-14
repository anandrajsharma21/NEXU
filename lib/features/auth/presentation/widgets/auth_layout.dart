import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme_context.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_logo.dart';

class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final VoidCallback? onBack;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;

            return Row(
              children: [
                if (wide) const Expanded(child: _BrandPanel()),

                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.all(
                        wide ? AppSpacing.xxl : AppSpacing.xl,
                      ),

                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),

                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,

                          children: [
                            if (onBack != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 16),

                                child: IconButton(
                                  tooltip: 'Go back',
                                  onPressed: onBack,
                                  icon: const Icon(Icons.arrow_back_rounded),
                                ),
                              ),

                            Row(
                              children: [
                                const AppLogo(size: 48, showShadow: false),

                                const SizedBox(width: 12),

                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      'nexu.',

                                      style: context.typography.headlineMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -1.5,
                                          ),
                                    ),
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: AppSpacing.xl),

                            Text(
                              title,

                              style: context.typography.displaySmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.5,
                              ),
                            ),

                            const SizedBox(height: 12),

                            Text(
                              subtitle,

                              style: context.typography.bodyLarge?.copyWith(
                                color: context.secondaryText,
                                height: 1.5,
                              ),
                            ),

                            const SizedBox(height: 32),

                            child,

                            const SizedBox(height: 32),

                            const Divider(),

                            const SizedBox(height: 16),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,

                              children: [
                                Icon(
                                  Icons.shield_outlined,
                                  size: 18,
                                  color: context.secondaryText,
                                ),

                                const SizedBox(width: 8),

                                Flexible(
                                  child: Text(
                                    'NEXU Business Workspace',

                                    style: context.typography.bodySmall
                                        ?.copyWith(
                                          color: context.secondaryText,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: [Color(0xFF312E81), Color(0xFF17152B), Color(0xFF090C15)],
        ),
      ),

      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(40),

          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,

            children: [
              const AppLogo(
                size: 130,
                showBackground: false,
                foregroundColor: Color(0xFFA5B4FC),
              ),

              const SizedBox(height: 32),

              const Text(
                'Everything in control.',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.5,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'Finance. Sales. Inventory.\n'
                'One powerful business workspace.',

                textAlign: TextAlign.center,

                style: TextStyle(
                  color: Color(0xFFC7D2FE),
                  fontSize: 17,
                  height: 1.6,
                ),
              ),

              const SizedBox(height: 40),

              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,

                children: [
                  _FeatureChip(icon: Icons.wallet_outlined, label: 'Finance'),

                  _FeatureChip(
                    icon: Icons.inventory_2_outlined,
                    label: 'Inventory',
                  ),

                  _FeatureChip(
                    icon: Icons.insights_outlined,
                    label: 'Analytics',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _FeatureChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),

      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),

        borderRadius: BorderRadius.circular(100),

        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(icon, color: const Color(0xFFC7D2FE), size: 18),

          const SizedBox(width: 8),

          Text(label, style: const TextStyle(color: Colors.white)),
        ],
      ),
    );
  }
}

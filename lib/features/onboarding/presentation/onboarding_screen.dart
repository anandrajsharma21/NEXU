import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/services/onboarding_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme_context.dart';
import '../../../core/widgets/app_widgets.dart';

import '../domain/onboarding_page.dart';

class OnboardingScreen extends StatefulWidget {
  final Widget? nextScreen;
  final VoidCallback? onFinished;

  const OnboardingScreen({super.key, this.nextScreen, this.onFinished})
    : assert(nextScreen != null || onFinished != null);

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();

  int _currentPage = 0;

  bool _isCompleting = false;

  final List<OnboardingPage> _pages = OnboardingPage.pages;

  bool get _isLastPage => _currentPage == _pages.length - 1;

  // ==================================================
  // COMPLETE ONBOARDING
  // ==================================================

  Future<void> _finishOnboarding() async {
    if (_isCompleting) return;

    setState(() {
      _isCompleting = true;
    });

    try {
      await OnboardingService.complete();

      if (!mounted) return;

      final onFinished = widget.onFinished;

      if (onFinished != null) {
        onFinished();
        return;
      }

      final reduceMotion = MediaQuery.of(context).disableAnimations;

      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (context, animation, secondaryAnimation) {
            return widget.nextScreen!;
          },

          transitionDuration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 400),

          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
        ),
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isCompleting = false;
      });

      AppSnackbar.error(
        context,
        'Unable to complete onboarding. Please try again.',
      );
    }
  }

  // ==================================================
  // PAGE NAVIGATION
  // ==================================================

  void _goToPage(int index) {
    if (_isCompleting ||
        !_pageController.hasClients ||
        index < 0 ||
        index >= _pages.length) {
      return;
    }

    HapticFeedback.selectionClick();

    if (context.reduceMotion) {
      _pageController.jumpToPage(index);
    } else {
      _pageController.animateToPage(
        index,

        duration: const Duration(milliseconds: 350),

        curve: Curves.easeOutCubic,
      );
    }
  }

  void _nextPage() {
    if (_isLastPage) {
      _finishOnboarding();
    } else {
      _goToPage(_currentPage + 1);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // ==================================================
  // MAIN SCREEN
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),

            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),

              child: Column(
                children: [
                  _buildHeader(),

                  const SizedBox(height: 12),

                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,

                      itemCount: _pages.length,

                      physics: _isCompleting
                          ? const NeverScrollableScrollPhysics()
                          : null,

                      onPageChanged: (index) {
                        setState(() {
                          _currentPage = index;
                        });
                      },

                      itemBuilder: (context, index) {
                        return _buildPage(_pages[index]);
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  _buildIndicators(),

                  const SizedBox(height: 20),

                  _buildBottomActions(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==================================================
  // HEADER
  // ==================================================

  Widget _buildHeader() {
    return Row(
      children: [
        const AppLogo(size: 38, showShadow: false),

        const SizedBox(width: 10),

        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'nexu.',
              style: context.typography.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
              ),
            ),
          ),
        ),

        TextButton(
          onPressed: _isCompleting ? null : _finishOnboarding,

          child: const Text('Skip'),
        ),
      ],
    );
  }

  // ==================================================
  // ONBOARDING PAGE
  // ==================================================

  Widget _buildPage(OnboardingPage page) {
    return LayoutBuilder(
      builder: (context, constraints) {
        Widget textContent = Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            Text(
              page.category,
              style: context.typography.labelLarge?.copyWith(
                color: context.primary,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 12),

            Text(
              page.title,

              style: context.typography.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.5,
                height: 1.15,
              ),
            ),

            const SizedBox(height: 14),

            Text(
              page.description,

              style: context.typography.bodyLarge?.copyWith(
                color: context.secondaryText,
                height: 1.6,
              ),
            ),

            const SizedBox(height: 22),

            ...page.features.map(
              (feature) => Padding(
                padding: const EdgeInsets.only(bottom: 12),

                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Icon(
                      Icons.check_circle_rounded,

                      size: 19,

                      color: context.isDark
                          ? const Color(0xFF6EE7B7)
                          : const Color(0xFF047857),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        feature,

                        style: context.typography.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );

        if (!context.reduceMotion) {
          textContent = textContent
              .animate()
              .fadeIn(delay: 100.ms, duration: 400.ms)
              .slideY(begin: 0.04, end: 0, duration: 450.ms);
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),

          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - 16 > 0
                  ? constraints.maxHeight - 16
                  : 0,
            ),

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,

              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: context.colors.primaryContainer,
                      borderRadius: context.cardRadius,
                    ),
                    child: Icon(
                      page.icon,
                      size: 40,
                      color: context.colors.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                textContent,
              ],
            ),
          ),
        );
      },
    );
  }

  // ==================================================
  // PAGE INDICATORS
  // ==================================================

  Widget _buildIndicators() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,

      children: List.generate(_pages.length, (index) {
        final active = index == _currentPage;

        return Semantics(
          button: true,
          selected: active,
          label: 'Page ${index + 1}',

          child: InkWell(
            onTap: _isCompleting ? null : () => _goToPage(index),

            borderRadius: BorderRadius.circular(100),

            child: SizedBox(
              height: 48,
              width: 48,

              child: Center(
                child: AnimatedContainer(
                  duration: context.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 250),

                  curve: Curves.easeInOut,

                  height: 6,

                  width: active ? 28 : 8,

                  decoration: BoxDecoration(
                    color: active ? context.primary : context.colors.outline,

                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // ==================================================
  // BOTTOM ACTIONS
  // ==================================================

  Widget _buildBottomActions() {
    return Column(
      children: [
        AppButton(
          label: _isLastPage ? 'Get started' : 'Continue',

          type: AppButtonType.gradient,

          trailingIcon: Icons.arrow_forward_rounded,

          isLoading: _isCompleting,

          onPressed: _isCompleting ? null : _nextPage,
        ),

        if (_currentPage > 0) ...[
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: _isCompleting ? null : () => _goToPage(_currentPage - 1),
            child: const Text('Back'),
          ),
        ],
      ],
    );
  }
}

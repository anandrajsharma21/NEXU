import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:nexu/app/app.dart';
import 'package:nexu/app/navigation/navigation_destination.dart';
import 'package:nexu/app/navigation/premium_bottom_navigation.dart';
import 'package:nexu/app/router/app_router.dart';
import 'package:nexu/app/router/app_routes.dart';
import 'package:nexu/core/constants/feature_availability.dart';
import 'package:nexu/core/providers/appearance_provider.dart';
import 'package:nexu/core/theme/app_design_style.dart';
import 'package:nexu/core/theme/app_palette.dart';
import 'package:nexu/features/auth/presentation/login_screen.dart';
import 'package:nexu/features/auth/presentation/forgot_password_screen.dart';
import 'package:nexu/features/auth/presentation/register_screen.dart';
import 'package:nexu/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:nexu/features/settings/presentation/more_screen.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  for (final screen in <Widget>[const LoginScreen(), const RegisterScreen()]) {
    testWidgets('${screen.runtimeType} shows Google on Android', (
      tester,
    ) async {
      await tester.pumpWidget(ProviderScope(child: MaterialApp(home: screen)));
      await tester.pumpAndSettle();
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.byType(TextFormField), findsWidgets);
    });
  }

  for (final screen in <Widget>[
    const LoginScreen(),
    const RegisterScreen(),
    const ForgotPasswordScreen(),
  ]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        '${screen.runtimeType} resizes without overflows in ${brightness.name}',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 650);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                theme: ThemeData(brightness: brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
                home: screen,
              ),
            ),
          );
          for (final width in [
            320.0,
            360.0,
            390.0,
            600.0,
            768.0,
            1024.0,
            1280.0,
            1440.0,
            1920.0,
          ]) {
            tester.view.physicalSize = Size(width, 650);
            await tester.pumpAndSettle();
            await tester.ensureVisible(find.byType(TextFormField).last);
            await tester.pumpAndSettle();
            expect(
              find.byType(TextFormField).last.hitTestable(),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull, reason: 'width $width');
          }
        },
      );
    }
  }

  testWidgets('Windows explains Google availability and keeps email login', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: LoginScreen())),
      );
      expect(
        find.text('Google Sign-In is available on Android and web.'),
        findsOneWidget,
      );
      expect(find.text('Continue with Google'), findsNothing);
      expect(find.byType(TextFormField), findsWidgets);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('More Tools and navigation agree with the release flag', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionProvider.overrideWith((_) => Stream.value(null)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: const MoreScreen(),
            bottomNavigationBar: PremiumBottomNavigation(
              selectedIndex: NexuNavigationDestination.destinations.length - 1,
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final visible = FeatureAvailability.showDevelopmentModules;
    expect(NexuNavigationDestination.destinations.map((entry) => entry.route), [
      AppRoutes.home,
      AppRoutes.finance,
      if (visible) ...[AppRoutes.sales, AppRoutes.stock],
      AppRoutes.more,
    ]);
    expect(find.text('Sales'), visible ? findsOneWidget : findsNothing);
    expect(find.text('Stock'), visible ? findsOneWidget : findsNothing);
    expect(find.text('Customers'), visible ? findsOneWidget : findsNothing);
    expect(
      find.text('Invoices and GST'),
      visible ? findsOneWidget : findsNothing,
    );
    for (final title in [
      'Taxation',
      'Automation',
      'AI Intelligence',
      'Notifications',
      'Coming soon',
    ]) {
      expect(find.text(title), findsNothing);
    }
    expect(find.text('Appearance'), findsOneWidget);
  });

  for (final design in AppDesignStyle.values) {
    for (final mode in ThemeMode.values) {
      testWidgets(
        '${design.name} ${mode.name} persists and applies its original theme',
        (tester) async {
          final initial = ProviderContainer();
          final appearance = initial.read(appearanceProvider.notifier);
          await appearance.setDesignStyle(design);
          await appearance.setThemeMode(mode);
          initial.dispose();

          final router = GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const Scaffold(body: Text('Theme probe')),
              ),
            ],
          );
          final restored = ProviderContainer(
            overrides: [appRouterProvider.overrideWithValue(router)],
          );
          addTearDown(restored.dispose);
          addTearDown(router.dispose);
          await restored.read(appearanceProvider.notifier).loadPreferences();

          final dispatcher = tester.binding.platformDispatcher;
          dispatcher.platformBrightnessTestValue = Brightness.dark;
          addTearDown(dispatcher.clearPlatformBrightnessTestValue);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: restored,
              child: const NexuApp(),
            ),
          );
          await tester.pumpAndSettle();

          final theme = Theme.of(tester.element(find.text('Theme probe')));
          final expected = mode == ThemeMode.light
              ? Brightness.light
              : Brightness.dark;
          expect(theme.brightness, expected);
          expect(
            theme.colorScheme.primary,
            AppPalette.resolve(design, expected).primary,
          );
          expect(
            theme.textTheme.headlineLarge!.fontFamily,
            startsWith('Manrope'),
          );
          final card = theme.cardTheme.shape! as RoundedRectangleBorder;
          expect(card.borderRadius, BorderRadius.circular(design.cardRadius));
          if (mode == ThemeMode.system) {
            dispatcher.platformBrightnessTestValue = Brightness.light;
            await tester.pumpAndSettle();
            expect(
              Theme.of(tester.element(find.text('Theme probe'))).brightness,
              Brightness.light,
            );
          }
          await tester.pumpWidget(const SizedBox.shrink());

          final clean = ProviderContainer();
          await clean.read(appearanceProvider.notifier).loadPreferences();
          await clean.read(appearanceProvider.notifier).resetAppearance();
          clean.dispose();
        },
      );
    }
  }
}

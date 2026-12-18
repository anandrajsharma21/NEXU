import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/localization/app_strings.dart';
import '../core/localization/language_preference.dart';
import '../core/providers/appearance_provider.dart';
import '../core/services/firebase_environment.dart';
import '../core/theme/app_theme_engine.dart';

import 'router/app_router.dart';

class NexuApp extends ConsumerWidget {
  const NexuApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);

    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      locale: ref.watch(languagePreferenceProvider).asData?.value?.locale,
      localizationsDelegates: AppStrings.delegates,
      supportedLocales: AppStrings.supportedLocales,

      debugShowCheckedModeBanner: false,

      theme: AppThemeEngine.light(appearance.designStyle),

      darkTheme: AppThemeEngine.dark(appearance.designStyle),

      themeMode: appearance.themeMode,

      themeAnimationDuration: const Duration(milliseconds: 250),

      themeAnimationCurve: Curves.easeInOut,

      // The Auth SDK renders its emulator warning below the Flutter view.
      builder: kIsWeb && FirebaseEnvironment.emulator
          ? (context, child) => Padding(
              padding: const EdgeInsets.only(bottom: 40),
              child: child,
            )
          : null,
      routerConfig: router,
    );
  }
}

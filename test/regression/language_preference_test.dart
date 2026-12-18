import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/app/navigation/app_sidebar.dart';
import 'package:nexu/app/navigation/premium_bottom_navigation.dart';
import 'package:nexu/core/localization/app_language.dart';
import 'package:nexu/core/localization/app_strings.dart';
import 'package:nexu/core/localization/language_preference.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('the preference reloads and can follow the device again', () async {
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);

    final first = ProviderContainer();
    addTearDown(first.dispose);
    expect(await first.read(languagePreferenceProvider.future), isNull);
    await first
        .read(languagePreferenceProvider.notifier)
        .select(AppLanguage.tamil);

    final second = ProviderContainer();
    addTearDown(second.dispose);
    expect(
      await second.read(languagePreferenceProvider.future),
      AppLanguage.tamil,
    );
    await second.read(languagePreferenceProvider.notifier).select(null);

    final third = ProviderContainer();
    addTearDown(third.dispose);
    expect(await third.read(languagePreferenceProvider.future), isNull);
  });

  testWidgets(
    'all languages render both navigation layouts at large text sizes',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      for (final size in [const Size(320, 700), const Size(1280, 800)]) {
        tester.view.physicalSize = size;
        for (final language in AppLanguage.values) {
          await tester.pumpWidget(
            ProviderScope(
              child: MaterialApp(
                locale: language.locale,
                localizationsDelegates: AppStrings.delegates,
                supportedLocales: AppStrings.supportedLocales,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
                home: Scaffold(
                  bottomNavigationBar: size.width < 600
                      ? PremiumBottomNavigation(
                          selectedIndex: 0,
                          onDestinationSelected: (_) {},
                        )
                      : null,
                  body: Builder(
                    builder: (context) {
                      final strings = AppStrings.of(context);
                      expect(strings.language, language);
                      expect(
                        MaterialLocalizations.of(context).okButtonLabel,
                        isNotEmpty,
                      );
                      for (final key in AppText.values) {
                        expect(strings.text(key), isNotEmpty);
                      }
                      expect(
                        Directionality.of(context),
                        const {'ar', 'ks', 'sd', 'ur'}.contains(language.code)
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                      );
                      return size.width < 600
                          ? const SizedBox.shrink()
                          : AppSidebar(
                              selectedIndex: 0,
                              onDestinationSelected: (_) {},
                            );
                    },
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(
            find.text(AppStrings(language).text(AppText.home)),
            findsOneWidget,
            reason: language.name,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${language.name} at ${size.width}',
          );
        }
      }
    },
  );
}

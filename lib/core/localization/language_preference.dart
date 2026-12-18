import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

final languagePreferenceProvider =
    AsyncNotifierProvider<LanguagePreference, AppLanguage?>(
      LanguagePreference.new,
    );

class LanguagePreference extends AsyncNotifier<AppLanguage?> {
  static const _key = 'nexu_language';
  final _preferences = SharedPreferencesAsync();

  @override
  Future<AppLanguage?> build() async =>
      AppLanguage.fromCode(await _preferences.getString(_key));

  Future<void> select(AppLanguage? language) async {
    if (language == null) {
      await _preferences.remove(_key);
    } else {
      await _preferences.setString(_key, language.code);
    }
    if (ref.mounted) state = AsyncData(language);
  }
}

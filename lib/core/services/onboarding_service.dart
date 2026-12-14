import 'package:shared_preferences/shared_preferences.dart';

class OnboardingService {
  OnboardingService._();

  static const String _key = 'onboarding_completed';

  static final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  static Future<bool> isCompleted() async {
    return await _preferences.getBool(_key) ?? false;
  }

  static Future<void> complete() async {
    await _preferences.setBool(_key, true);
  }

  static Future<void> reset() async {
    await _preferences.remove(_key);
  }
}

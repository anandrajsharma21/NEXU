import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalAttemptIds {
  LocalAttemptIds(String namespace, String organizationId, String userId)
    : prefix =
          'nexu.$namespace.${base64Url.encode(utf8.encode(jsonEncode([organizationId, userId])))}.';
  final String prefix;
  final _preferences = SharedPreferencesAsync();

  Future<List<String>> read() async {
    final keys = await _preferences.getKeys();
    return keys
        .where((key) => key.startsWith(prefix))
        .map((key) => key.substring(prefix.length))
        .toList()
      ..sort();
  }

  Future<void> remember(String id) => _preferences.setBool('$prefix$id', true);
  Future<void> forget(String id) => _preferences.remove('$prefix$id');
}

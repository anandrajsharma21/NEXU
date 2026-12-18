import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../inventory/data/inventory_repository.dart';
import '../domain/stock_notice.dart';

class NoticePreferences {
  NoticePreferences(InventoryScope scope)
    : _key =
          'nexu_stock_read:${jsonEncode([scope.userId, scope.organizationId])}';

  final String _key;
  final _preferences = SharedPreferencesAsync();
  static Future<void>? _writes;

  Future<Map<String, String>> load() async {
    await _writes;
    return _load();
  }

  Future<Map<String, String>> _load() async {
    final saved = await _preferences.getString(_key);
    if (saved == null) return {};
    final Object? decoded;
    try {
      decoded = jsonDecode(saved);
    } on FormatException {
      return {};
    }
    if (decoded is! Map<String, dynamic>) return {};
    return {
      for (final entry in decoded.entries)
        if (entry.value is String) entry.key: entry.value as String,
    };
  }

  Future<Map<String, String>> markRead(Iterable<StockNotice> notices) {
    final updated = {for (final notice in notices) notice.id: notice.revision};
    final write = (_writes ?? Future<void>.value()).then((_) async {
      final read = (await _load())..addAll(updated);
      await _preferences.setString(_key, jsonEncode(read));
      return read;
    });
    final pending = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    _writes = pending;
    pending.then((_) {
      if (identical(_writes, pending)) _writes = null;
    });
    return write;
  }
}

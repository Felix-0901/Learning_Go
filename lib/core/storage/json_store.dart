import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'key_value_store.dart';

typedef JsonMap = Map<String, dynamic>;

/// 在 [KeyValueStore] 上讀寫 JSON。
///
/// 讀取採寬容策略：單筆壞掉只略過那一筆，並把原始內容另存到 `<key>.corrupt`，
/// 避免下一次儲存把還救得回來的資料覆蓋掉。
class JsonStore {
  JsonStore(this._store);

  final KeyValueStore _store;

  static String quarantineKey(String key) => '$key.corrupt';

  Future<List<T>> readList<T>(String key, T Function(JsonMap) decode) async {
    final raw = await _store.read(key);
    if (raw == null || raw.isEmpty) return [];

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException catch (e) {
      await _quarantine(key, raw, e);
      return [];
    }
    if (decoded is! List) {
      await _quarantine(key, raw, 'expected a list');
      return [];
    }

    final items = <T>[];
    Object? firstError;
    for (final entry in decoded) {
      try {
        items.add(decode((entry as Map).cast<String, dynamic>()));
      } catch (e) {
        firstError ??= e;
      }
    }
    if (firstError != null) await _quarantine(key, raw, firstError);
    return items;
  }

  Future<JsonMap> readMap(String key) async {
    final raw = await _store.read(key);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return decoded.cast<String, dynamic>();
      await _quarantine(key, raw, 'expected a map');
    } on FormatException catch (e) {
      await _quarantine(key, raw, e);
    }
    return {};
  }

  Future<void> write(String key, Object value) =>
      _store.write(key, jsonEncode(value));

  Future<void> remove(String key) => _store.remove(key);

  Future<void> _quarantine(String key, String raw, Object reason) async {
    debugPrint('JsonStore: "$key" 有無法解析的內容（$reason），原始資料已保留');
    await _store.write(quarantineKey(key), raw);
  }
}

/// JSON 數值在不同平台可能是 int 或 double，統一轉成 int。
int? asInt(Object? value) => value is num ? value.toInt() : null;

DateTime? asDateTime(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

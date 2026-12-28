import 'package:shared_preferences/shared_preferences.dart';

/// 字串鍵值儲存的最小介面，讓狀態層不直接依賴平台外掛。
abstract interface class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class StorageWriteException implements Exception {
  const StorageWriteException(this.key);

  final String key;

  @override
  String toString() => 'StorageWriteException: 無法寫入 "$key"';
}

/// 沿用舊版 App 的 SharedPreferences 檔案與鍵名，升級後資料原地可讀。
class SharedPreferencesStore implements KeyValueStore {
  SharedPreferencesStore(this._prefs);

  static Future<SharedPreferencesStore> open() async =>
      SharedPreferencesStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;

  @override
  Future<String?> read(String key) async {
    // 舊資料若以其他型別寫入，getString 會丟 TypeError；視為沒有資料。
    final value = _prefs.get(key);
    return value is String ? value : null;
  }

  @override
  Future<void> write(String key, String value) async {
    if (!await _prefs.setString(key, value)) throw StorageWriteException(key);
  }

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// 測試與示範模式使用，不會落地。
class MemoryStore implements KeyValueStore {
  MemoryStore([Map<String, String>? initial]) : data = {...?initial};

  final Map<String, String> data;

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<void> remove(String key) async => data.remove(key);
}

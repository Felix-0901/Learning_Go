import 'dart:convert';

import '../../../core/constants/storage_keys.dart';
import '../../../core/storage/json_store.dart';
import '../../../core/storage/key_value_store.dart';
import '../../tasks/domain/study_task.dart';
import '../../timer/domain/study_log.dart';

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 備份檔內容的摘要，匯入前讓使用者確認。
typedef BackupSummary = ({
  DateTime? exportedAt,
  int todos,
  int homeworks,
  int studyDays,
});

/// 任務、讀書紀錄與設定的 JSON 備份。錄音與影像是檔案，不包含在內。
class Backup {
  const Backup._(this._data, this.summary);

  static const _format = 'learninggo-backup';
  static const _version = 1;

  static const _keys = [
    StorageKeys.todos,
    StorageKeys.homeworks,
    StorageKeys.studyDays,
    StorageKeys.timerConfig,
    StorageKeys.settings,
  ];

  final JsonMap _data;
  final BackupSummary summary;

  static Future<String> export(KeyValueStore store, DateTime now) async {
    final data = <String, Object?>{};
    for (final key in _keys) {
      final raw = await store.read(key);
      if (raw != null) data[key] = jsonDecode(raw);
    }
    return const JsonEncoder.withIndent('  ').convert({
      'format': _format,
      'version': _version,
      'exportedAt': now.toIso8601String(),
      'data': data,
    });
  }

  /// 解析並逐筆驗證。任何一筆讀不懂就整份拒絕，不會只還原一半。
  static Backup parse(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException {
      throw const BackupFormatException('這不是有效的備份檔');
    }
    if (json is! Map || json['format'] != _format || json['data'] is! Map) {
      throw const BackupFormatException('這不是 LearningGO 的備份檔');
    }
    final version = asInt(json['version']);
    if (version == null || version > _version) {
      throw const BackupFormatException('備份檔來自較新的版本，請先更新 App');
    }
    final data = (json['data'] as Map).cast<String, dynamic>();
    try {
      int count(String key, void Function(JsonMap) decode) {
        final items = (data[key] as List?) ?? const [];
        for (final item in items) {
          decode((item as Map).cast<String, dynamic>());
        }
        return items.length;
      }

      for (final key in [StorageKeys.timerConfig, StorageKeys.settings]) {
        if (data[key] != null && data[key] is! Map) throw TypeError();
      }
      return Backup._(data, (
        exportedAt: asDateTime(json['exportedAt']),
        todos: count(StorageKeys.todos, TodoTask.fromJson),
        homeworks: count(StorageKeys.homeworks, HomeworkTask.fromJson),
        studyDays: count(StorageKeys.studyDays, StudyDay.fromJson),
      ));
    } catch (_) {
      throw const BackupFormatException('備份檔的內容不完整或已損壞');
    }
  }

  /// 以備份內容取代目前的資料；備份裡沒有的項目會清空。
  Future<void> restore(KeyValueStore store) async {
    for (final key in _keys) {
      final value = _data[key];
      if (value == null) {
        await store.remove(key);
      } else {
        await store.write(key, jsonEncode(value));
      }
    }
  }
}

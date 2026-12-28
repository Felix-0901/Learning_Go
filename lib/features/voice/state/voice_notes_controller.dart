import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/files/app_files.dart';
import '../../../core/storage/json_store.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/id.dart';
import '../domain/voice_note.dart';

/// 語音筆記清單與對應的音檔。
class VoiceNotesController extends ChangeNotifier {
  VoiceNotesController(this._store, this._folder, {this._clock = DateTime.now});

  final JsonStore _store;
  final AppFolder _folder;
  final Clock _clock;

  List<VoiceNote> _notes = [];

  /// 新的在前。
  List<VoiceNote> get notes => List.unmodifiable(_notes);

  Future<void> load() async {
    _notes = await _store.readList(StorageKeys.voiceNotes, VoiceNote.fromJson)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
  }

  VoiceNote? byId(String id) {
    for (final note in _notes) {
      if (note.id == id) return note;
    }
    return null;
  }

  /// 音檔的實際路徑；檔案不存在時為 null。
  Future<String?> audioPath(VoiceNote note) async {
    if (kIsWeb) return null;
    final file = await _folder.file(note.fileName);
    return await file.exists() ? file.path : null;
  }

  /// 把外部音檔複製進 App 並建立筆記。
  Future<VoiceNote> import(String path, {required String displayName}) async {
    final now = _clock();
    final fileName =
        'import_${now.millisecondsSinceEpoch}${extensionOf(displayName)}';
    await File(path).copy((await _folder.file(fileName)).path);
    final extension = extensionOf(displayName);
    final note = VoiceNote(
      id: newId(),
      name: displayName.substring(0, displayName.length - extension.length),
      fileName: fileName,
      createdAt: now,
    );
    await add(note);
    return note;
  }

  Future<void> add(VoiceNote note) {
    _notes = [note, ..._notes];
    return _commit();
  }

  /// 以目前的內容為基礎更新，避免長時間轉寫後用舊的副本蓋掉新名稱。
  Future<void> update(String id, VoiceNote Function(VoiceNote note) change) {
    _notes = [for (final n in _notes) n.id == id ? change(n) : n];
    return _commit();
  }

  /// 刪除紀錄與音檔。先移除紀錄，即使檔案刪除失敗也不會留下打不開的項目。
  Future<void> remove(String id) async {
    final note = byId(id);
    if (note == null) return;
    _notes = [..._notes.where((n) => n.id != id)];
    await _commit();
    if (!kIsWeb) await _folder.delete(note.fileName);
  }

  Future<void> _commit() {
    notifyListeners();
    return _store.write(StorageKeys.voiceNotes, [
      for (final n in _notes) n.toJson(),
    ]);
  }
}

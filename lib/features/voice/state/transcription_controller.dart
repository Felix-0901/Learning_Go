import 'package:flutter/foundation.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/storage/json_store.dart';
import '../domain/speech_engine.dart';
import '../domain/voice_note.dart';
import 'voice_notes_controller.dart';

sealed class TranscriptionState {
  const TranscriptionState();
}

final class TranscriptionIdle extends TranscriptionState {
  const TranscriptionIdle();
}

/// 正在檢查或安裝模型。
final class PreparingModel extends TranscriptionState {
  const PreparingModel(this.noteId);

  final String noteId;
}

/// 需要使用者同意下載。
final class ModelRequired extends TranscriptionState {
  const ModelRequired(this.noteId, this.downloadBytes);

  final String noteId;
  final int downloadBytes;
}

final class DownloadingModel extends TranscriptionState {
  const DownloadingModel(this.noteId, this.progress);

  final String noteId;
  final double progress;
}

final class Transcribing extends TranscriptionState {
  const Transcribing(this.noteId, this.progress);

  final String noteId;
  final double progress;
}

final class TranscriptionFailed extends TranscriptionState {
  const TranscriptionFailed(this.noteId, this.message);

  final String noteId;
  final String message;
}

/// 轉寫流程，一次只處理一則。離開頁面後仍會繼續，結果直接存進筆記。
class TranscriptionController extends ChangeNotifier {
  TranscriptionController(this._engine, this._notes, this._store);

  static const _missingAudio = '找不到這則錄音的音檔';

  final SpeechEngine _engine;
  final VoiceNotesController _notes;
  final JsonStore _store;

  TranscriptionState _state = const TranscriptionIdle();
  SpeechLanguage _language = SpeechLanguage.chinese;
  bool _supported = true;

  TranscriptionState get state => _state;
  SpeechLanguage get language => _language;

  /// 此平台能否在裝置上轉寫。
  bool get isSupported => _supported;

  bool get isBusy => switch (_state) {
    PreparingModel() || DownloadingModel() || Transcribing() => true,
    _ => false,
  };

  /// 目前的狀態屬於哪一則筆記。
  String? get activeNoteId => switch (_state) {
    TranscriptionIdle() => null,
    PreparingModel(:final noteId) ||
    ModelRequired(:final noteId) ||
    DownloadingModel(:final noteId) ||
    Transcribing(:final noteId) ||
    TranscriptionFailed(:final noteId) => noteId,
  };

  Future<void> load() async {
    _supported = _engine is! UnsupportedSpeechEngine;
    final json = await _store.readMap(StorageKeys.voiceSettings);
    _language = SpeechLanguage.values.firstWhere(
      (l) => l.code == json['language'],
      orElse: () => SpeechLanguage.chinese,
    );
    notifyListeners();
  }

  Future<void> setLanguage(SpeechLanguage language) {
    _language = language;
    notifyListeners();
    return _store.write(StorageKeys.voiceSettings, {'language': language.code});
  }

  /// 確認模型後開始轉寫；模型不存在時停在 [ModelRequired]，不會自動下載。
  Future<void> transcribe(VoiceNote note) async {
    if (isBusy) return;
    _set(PreparingModel(note.id));
    try {
      // 先確認音檔還在，免得下載完模型才發現沒有東西可以轉。
      if (await _notes.audioPath(note) == null) {
        _set(TranscriptionFailed(note.id, _missingAudio));
        return;
      }
      switch (await _engine.prepare()) {
        case SpeechModelReady():
          await _run(note.id);
        case SpeechModelMissing(:final downloadBytes):
          _set(ModelRequired(note.id, downloadBytes));
        case SpeechModelUnsupported():
          _set(TranscriptionFailed(note.id, '此平台不支援語音辨識'));
      }
    } catch (e) {
      _fail(note.id, e);
    }
  }

  /// 使用者同意後下載模型，完成後接著轉寫。
  Future<void> downloadAndTranscribe() async {
    final current = _state;
    if (current is! ModelRequired) return;
    final id = current.noteId;
    _set(DownloadingModel(id, 0));
    try {
      await _engine.download((progress) {
        final shown = _state;
        // 每 1% 更新一次即可，不必每個封包都重繪。
        if (shown is DownloadingModel &&
            (progress - shown.progress >= 0.01 || progress == 1)) {
          _set(DownloadingModel(id, progress));
        }
      });
      await _run(id);
    } catch (e) {
      _fail(id, e);
    }
  }

  void cancelDownload() {
    if (_state is DownloadingModel) _engine.cancelDownload();
  }

  void dismiss() {
    if (!isBusy) _set(const TranscriptionIdle());
  }

  Future<void> _run(String noteId) async {
    final note = _notes.byId(noteId);
    final path = note == null ? null : await _notes.audioPath(note);
    if (path == null) {
      _set(TranscriptionFailed(noteId, _missingAudio));
      return;
    }
    _set(Transcribing(noteId, 0));
    final text = await _engine.transcribe(
      path,
      language: _language,
      onProgress: (progress) {
        if (_state is Transcribing) _set(Transcribing(noteId, progress));
      },
    );
    await _notes.update(noteId, (n) => n.copyWith(transcript: text));
    _set(const TranscriptionIdle());
  }

  void _fail(String noteId, Object error) {
    debugPrint('Transcription failed: $error');
    _set(
      TranscriptionFailed(
        noteId,
        error is SpeechException ? error.message : '轉寫時發生錯誤，請再試一次',
      ),
    );
  }

  void _set(TranscriptionState state) {
    _state = state;
    notifyListeners();
  }
}

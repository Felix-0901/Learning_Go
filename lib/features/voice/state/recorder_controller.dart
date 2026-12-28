import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/files/app_files.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id.dart';
import '../domain/audio_capture.dart';
import '../domain/voice_note.dart';
import 'voice_notes_controller.dart';

enum RecorderStatus { idle, starting, recording, interrupted, saving }

/// 錄音流程。停止後自動存成語音筆記，不需要再按一次儲存。
class RecorderController extends ChangeNotifier {
  RecorderController(
    this._capture,
    this._folder,
    this._notes, {
    this._clock = DateTime.now,
  });

  final AudioCapture _capture;
  final AppFolder _folder;
  final VoiceNotesController _notes;
  final Clock _clock;

  final ValueNotifier<double> level = ValueNotifier(0);
  final List<StreamSubscription<Object?>> _subscriptions = [];

  RecorderStatus _status = RecorderStatus.idle;
  String? _error;
  String? _fileName;
  DateTime? _startedAt;
  DateTime? _resumedAt;
  Duration _captured = Duration.zero;

  RecorderStatus get status => _status;
  bool get isActive =>
      _status == RecorderStatus.recording ||
      _status == RecorderStatus.interrupted;
  String? get error => _error;

  /// 實際收音的長度，不含中斷。
  Duration get elapsed {
    final resumed = _resumedAt;
    return resumed == null
        ? _captured
        : _captured + _clock().difference(resumed);
  }

  Future<void> start() async {
    if (_status != RecorderStatus.idle) return;
    _error = null;
    _set(RecorderStatus.starting);
    try {
      if (!await _capture.requestPermission()) {
        _fail('沒有麥克風權限，請到系統設定允許後再試一次');
        return;
      }
      final now = _clock();
      final name = 'rec_${now.millisecondsSinceEpoch}.m4a';
      await _capture.start((await _folder.file(name)).path);
      _fileName = name;
      _startedAt = _resumedAt = _clock();
      _captured = Duration.zero;
      _subscriptions
        ..add(_capture.levels.listen((v) => level.value = v))
        ..add(_capture.capturing.listen(_onCapturing));
      _set(RecorderStatus.recording);
    } catch (e) {
      debugPrint('Recording failed to start: $e');
      _fail('無法開始錄音，麥克風可能正被其他 App 使用');
    }
  }

  /// 停止並存檔，回傳新的筆記；失敗時為 null。
  Future<VoiceNote?> stop() async {
    if (!isActive) return null;
    final duration = elapsed;
    _set(RecorderStatus.saving);
    try {
      await _capture.stop();
      final startedAt = _startedAt!;
      final note = VoiceNote(
        id: newId(),
        name:
            '錄音 ${startedAt.month}/${startedAt.day} '
            '${Formatters.time(startedAt)}',
        fileName: _fileName!,
        createdAt: startedAt,
        duration: duration,
      );
      await _notes.add(note);
      _reset();
      return note;
    } catch (e) {
      debugPrint('Recording failed to stop: $e');
      _fail('錄音沒有存成功，請確認裝置的儲存空間');
      return null;
    }
  }

  Future<void> discard() async {
    if (!isActive) return;
    _set(RecorderStatus.saving);
    try {
      await _capture.cancel();
    } catch (e) {
      debugPrint('Recording failed to cancel: $e');
    }
    _reset();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  void _onCapturing(bool capturing) {
    if (!isActive) return;
    if (!capturing && _resumedAt != null) {
      _captured = elapsed;
      _resumedAt = null;
      _set(RecorderStatus.interrupted);
    } else if (capturing && _resumedAt == null) {
      _resumedAt = _clock();
      _set(RecorderStatus.recording);
    }
  }

  void _fail(String message) {
    _error = message;
    _reset();
  }

  void _reset() {
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    _subscriptions.clear();
    level.value = 0;
    _fileName = null;
    _startedAt = _resumedAt = null;
    _captured = Duration.zero;
    _set(RecorderStatus.idle);
  }

  void _set(RecorderStatus status) {
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
    level.dispose();
    unawaited(_capture.dispose());
    super.dispose();
  }
}

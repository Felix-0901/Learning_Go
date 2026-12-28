import 'dart:async';

import 'package:learning_go/features/voice/domain/audio_capture.dart';
import 'package:learning_go/features/voice/domain/audio_playback.dart';
import 'package:learning_go/features/voice/domain/speech_engine.dart';

class FakeAudioCapture implements AudioCapture {
  bool permission = true;
  Object? startError;
  Object? stopError;
  final List<String> calls = [];
  final levelEvents = StreamController<double>.broadcast();
  final capturingEvents = StreamController<bool>.broadcast(sync: true);

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<void> start(String path) async {
    if (startError case final error?) throw error;
    calls.add('start');
  }

  @override
  Future<void> stop() async {
    if (stopError case final error?) throw error;
    calls.add('stop');
  }

  @override
  Future<void> cancel() async => calls.add('cancel');

  @override
  Stream<double> get levels => levelEvents.stream;

  @override
  Stream<bool> get capturing => capturingEvents.stream;

  @override
  Future<void> dispose() async {
    unawaited(levelEvents.close());
    unawaited(capturingEvents.close());
  }
}

class FakeSpeechEngine implements SpeechEngine {
  SpeechModelStatus status = const SpeechModelReady();
  String result = '測試逐字稿';
  Object? error;
  bool cancelled = false;
  SpeechLanguage? usedLanguage;

  @override
  Future<SpeechModelStatus> prepare() async => status;

  @override
  Future<void> download(void Function(double progress) onProgress) async {
    if (error case final e?) throw e;
    onProgress(0.5);
    onProgress(1);
    status = const SpeechModelReady();
  }

  @override
  void cancelDownload() => cancelled = true;

  @override
  Future<String> transcribe(
    String path, {
    required SpeechLanguage language,
    required void Function(double progress) onProgress,
  }) async {
    usedLanguage = language;
    onProgress(0.4);
    if (error case final e?) throw e;
    return result;
  }
}

class FakeAudioPlayback implements AudioPlayback {
  final _position = StreamController<Duration>.broadcast();
  final _completed = StreamController<void>.broadcast();

  @override
  Future<Duration> open(String path) async => const Duration(minutes: 3);

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Stream<Duration> get position => _position.stream;

  @override
  Stream<void> get completed => _completed.stream;

  @override
  Future<void> dispose() async {}
}

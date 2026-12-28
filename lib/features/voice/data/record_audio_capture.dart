import 'package:record/record.dart';

import '../domain/audio_capture.dart';

class RecordAudioCapture implements AudioCapture {
  final _recorder = AudioRecorder();

  static const _config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    // 單聲道人聲 64 kbps 已足夠，一小時約 29 MB。
    bitRate: 64000,
    sampleRate: 44100,
    numChannels: 1,
    // 來電結束後自動繼續，不必重新開始錄音。
    audioInterruption: AudioInterruptionMode.pauseResume,
  );

  /// 低於這個分貝視為安靜。
  static const _floorDb = -50.0;

  @override
  Future<bool> requestPermission() => _recorder.hasPermission();

  @override
  Future<void> start(String path) => _recorder.start(_config, path: path);

  @override
  Future<void> stop() => _recorder.stop();

  @override
  Future<void> cancel() => _recorder.cancel();

  @override
  Stream<double> get levels => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      .map((a) => (1 - a.current / _floorDb).clamp(0.0, 1.0));

  @override
  Stream<bool> get capturing =>
      _recorder.onStateChanged().map((s) => s == RecordState.record);

  @override
  Future<void> dispose() => _recorder.dispose();
}

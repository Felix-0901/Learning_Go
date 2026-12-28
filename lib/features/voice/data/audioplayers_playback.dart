import 'package:audioplayers/audioplayers.dart';

import '../domain/audio_playback.dart';

class AudioplayersPlayback implements AudioPlayback {
  // 播完停在結尾而不釋放，可以直接重播。
  final _player = AudioPlayer()..setReleaseMode(ReleaseMode.stop);

  @override
  Future<Duration> open(String path) async {
    await _player.setSource(DeviceFileSource(path));
    return await _player.getDuration() ?? Duration.zero;
  }

  @override
  Future<void> play() => _player.resume();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Stream<Duration> get position => _player.onPositionChanged;

  @override
  Stream<void> get completed => _player.onPlayerComplete;

  @override
  Future<void> dispose() => _player.dispose();
}

/// 音檔播放的邊界，一個實例對應一個開啟中的檔案。
abstract interface class AudioPlayback {
  /// 載入檔案並回傳長度。
  Future<Duration> open(String path);

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);

  Stream<Duration> get position;
  Stream<void> get completed;

  Future<void> dispose();
}

typedef AudioPlaybackFactory = AudioPlayback Function();

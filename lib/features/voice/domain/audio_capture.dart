/// 麥克風錄音的邊界。
abstract interface class AudioCapture {
  Future<bool> requestPermission();

  /// 開始寫入 [path]；裝置無法錄音時丟出例外。
  Future<void> start(String path);

  /// 停止並完成檔案。
  Future<void> stop();

  /// 停止並刪除未完成的檔案。
  Future<void> cancel();

  /// 音量，0（安靜）到 1（最大）。
  Stream<double> get levels;

  /// 是否正在收音；來電等中斷會變成 false。
  Stream<bool> get capturing;

  Future<void> dispose();
}

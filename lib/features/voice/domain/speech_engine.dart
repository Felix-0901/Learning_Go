/// 轉寫語言。[code] 為 Whisper 的語言代碼。
enum SpeechLanguage {
  auto('auto', '自動判斷'),
  chinese('zh', '中文'),
  english('en', '英文'),
  japanese('ja', '日文');

  const SpeechLanguage(this.code, this.label);

  final String code;
  final String label;
}

sealed class SpeechModelStatus {
  const SpeechModelStatus();
}

/// 可以直接轉寫。
final class SpeechModelReady extends SpeechModelStatus {
  const SpeechModelReady();
}

/// 需要下載才能使用。
final class SpeechModelMissing extends SpeechModelStatus {
  const SpeechModelMissing(this.downloadBytes);

  final int downloadBytes;
}

/// 此平台沒有原生實作。
final class SpeechModelUnsupported extends SpeechModelStatus {
  const SpeechModelUnsupported();
}

class SpeechException implements Exception {
  const SpeechException(this.message);

  /// 可以直接顯示給使用者的說明。
  final String message;

  @override
  String toString() => message;
}

/// 裝置端語音辨識的邊界。
abstract interface class SpeechEngine {
  /// 確認模型狀態；安裝檔有內建模型時會在這裡完成安裝。
  Future<SpeechModelStatus> prepare();

  /// 下載模型，[onProgress] 為 0 到 1。
  Future<void> download(void Function(double progress) onProgress);

  void cancelDownload();

  /// 轉寫音檔，每段一行；沒有語音則回傳空字串，失敗丟出 [SpeechException]。
  Future<String> transcribe(
    String path, {
    required SpeechLanguage language,
    required void Function(double progress) onProgress,
  });
}

class UnsupportedSpeechEngine implements SpeechEngine {
  const UnsupportedSpeechEngine();

  @override
  Future<SpeechModelStatus> prepare() async => const SpeechModelUnsupported();

  @override
  Future<void> download(void Function(double progress) onProgress) =>
      throw const SpeechException('此平台不支援語音辨識');

  @override
  void cancelDownload() {}

  @override
  Future<String> transcribe(
    String path, {
    required SpeechLanguage language,
    required void Function(double progress) onProgress,
  }) => throw const SpeechException('此平台不支援語音辨識');
}

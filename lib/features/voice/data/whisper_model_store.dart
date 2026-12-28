import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../domain/speech_engine.dart';

class WhisperModelSpec {
  const WhisperModelSpec({
    required this.uri,
    required this.sizeBytes,
    required this.sha256,
  });

  final Uri uri;
  final int sizeBytes;
  final String sha256;
}

/// 管理裝置上的 Whisper 模型檔：檢查、由安裝檔複製，或下載。
///
/// 寫入都先到暫存檔，確認完整後才更名，中途失敗不會留下看似可用的檔案。
class WhisperModelStore {
  WhisperModelStore({
    required this.spec,
    required this.target,
    required this.loadBundled,
    this._createClient = HttpClient.new,
  });

  /// ggml 模型檔開頭的識別碼（小端序的 0x67676d6c）。
  static const _magic = [0x6c, 0x6d, 0x67, 0x67];
  static const _chunkSize = 4 * 1024 * 1024;

  final WhisperModelSpec spec;
  final Future<File> Function() target;

  /// 讀取內建於安裝檔的模型；沒有內建時回傳 null。
  final Future<ByteData?> Function() loadBundled;
  final HttpClient Function() _createClient;

  HttpClient? _activeClient;

  /// 檔案大小與識別碼都符合才算可用。
  Future<bool> isInstalled() async {
    final file = await target();
    if (!await file.exists() || await file.length() != spec.sizeBytes) {
      return false;
    }
    final reader = await file.open();
    try {
      return _hasMagic(await reader.read(_magic.length));
    } finally {
      await reader.close();
    }
  }

  /// 從安裝檔複製模型，成功回傳 true。
  ///
  /// 原始碼以 Git LFS 追蹤模型，沒有拉取 LFS 就建置時，資產會是一百多位元組的
  /// 指標檔。那不是模型，回傳 false 讓呼叫端改走下載。
  Future<bool> installBundled() async {
    final data = await loadBundled();
    if (data == null || data.lengthInBytes != spec.sizeBytes) return false;
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (!_hasMagic(bytes)) return false;

    await _writeThenRename((sink) async {
      for (var i = 0; i < bytes.length; i += _chunkSize) {
        final end = (i + _chunkSize).clamp(0, bytes.length);
        sink.add(Uint8List.sublistView(bytes, i, end));
        // 分段寫入，讓畫面有機會更新。
        await sink.flush();
      }
    });
    return true;
  }

  Future<void> download(void Function(double progress) onProgress) async {
    if (_activeClient != null) throw const SpeechException('正在下載中');
    final client = _activeClient = _createClient();
    try {
      final response = await (await client.getUrl(spec.uri)).close();
      if (response.statusCode != HttpStatus.ok) {
        throw SpeechException('下載失敗，伺服器回應 ${response.statusCode}');
      }
      final digest = _DigestSink();
      final hasher = sha256.startChunkedConversion(digest);
      var received = 0;
      await _writeThenRename((sink) async {
        await sink.addStream(
          response.map((chunk) {
            hasher.add(chunk);
            received += chunk.length;
            onProgress((received / spec.sizeBytes).clamp(0.0, 1.0));
            return chunk;
          }),
        );
        hasher.close();
        if (received != spec.sizeBytes || '${digest.value}' != spec.sha256) {
          throw const SpeechException('下載的檔案不完整，請重試');
        }
      });
    } on SpeechException {
      rethrow;
    } on IOException {
      // 取消時會強制關閉連線，同樣走到這裡。
      throw SpeechException(_activeClient == null ? '已取消下載' : '連線中斷，請確認網路後重試');
    } finally {
      client.close(force: true);
      _activeClient = null;
    }
  }

  void cancelDownload() {
    final client = _activeClient;
    _activeClient = null;
    client?.close(force: true);
  }

  Future<void> _writeThenRename(
    Future<void> Function(IOSink sink) write,
  ) async {
    final file = await target();
    await file.parent.create(recursive: true);
    final partial = File('${file.path}.part');
    final sink = partial.openWrite();
    var closed = false;
    try {
      await write(sink);
      await sink.close();
      closed = true;
      await partial.rename(file.path);
    } catch (_) {
      if (!closed) {
        await sink.close().then<void>((_) {}, onError: (Object _) {});
      }
      if (await partial.exists()) await partial.delete();
      rethrow;
    }
  }

  static bool _hasMagic(List<int> bytes) {
    if (bytes.length < _magic.length) return false;
    for (var i = 0; i < _magic.length; i++) {
      if (bytes[i] != _magic[i]) return false;
    }
    return true;
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:whisper_ggml/whisper_ggml.dart';

import '../domain/speech_engine.dart';
import 'whisper_model_store.dart';

SpeechEngine createSpeechEngine() => WhisperSpeechEngine();

/// 以 whisper.cpp 在裝置上轉寫，音檔不會離開手機。
class WhisperSpeechEngine implements SpeechEngine {
  WhisperSpeechEngine();

  static const _model = WhisperModel.base;
  static const _asset = 'assets/models/ggml-base.bin';

  final _paths = WhisperController();

  late final _store = WhisperModelStore(
    spec: WhisperModelSpec(
      uri: _model.modelUri,
      sizeBytes: _model.sizeBytes,
      sha256: _model.sha256,
    ),
    target: () async => File(await _paths.getPath(_model)),
    loadBundled: () async {
      try {
        return await rootBundle.load(_asset);
      } on FlutterError {
        return null;
      }
    },
  );

  @override
  Future<SpeechModelStatus> prepare() async {
    if (await _store.isInstalled() || await _store.installBundled()) {
      return const SpeechModelReady();
    }
    return SpeechModelMissing(_model.sizeBytes);
  }

  @override
  Future<void> download(void Function(double progress) onProgress) =>
      _store.download(onProgress);

  @override
  void cancelDownload() => _store.cancelDownload();

  @override
  Future<String> transcribe(
    String path, {
    required SpeechLanguage language,
    required void Function(double progress) onProgress,
  }) async {
    final cores = Platform.numberOfProcessors;
    try {
      // 不用 WhisperController.transcribe：它會吞掉例外並回傳 null，
      // 無法分辨「失敗」與「沒有語音」。
      final response = await const Whisper(model: _model).transcribe(
        modelPath: await _paths.getPath(_model),
        transcribeRequest: TranscribeRequest(
          audio: path,
          language: language.code,
          threads: cores > 6 ? 6 : (cores > 2 ? cores - 1 : cores),
          // Whisper 的中文輸出常是簡體，用繁體開頭引導字形。
          initialPrompt: language == SpeechLanguage.chinese
              ? '以下是繁體中文的內容。'
              : null,
          // 長錄音遇到雜訊時，前文會讓同一句話不斷重複，因此各段獨立解碼。
          maxContext: 0,
        ),
        onProgress: (percent) => onProgress(percent / 100),
      );
      return [
        for (final segment in response.segments ?? const [])
          if (segment.text.trim().isNotEmpty) segment.text.trim(),
      ].join('\n');
    } catch (e, s) {
      debugPrint('Whisper transcription failed: $e\n$s');
      throw const SpeechException('轉寫失敗，請確認音檔可以播放後再試一次');
    }
  }
}

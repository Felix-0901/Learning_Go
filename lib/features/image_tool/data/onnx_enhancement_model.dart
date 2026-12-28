import 'package:flutter/foundation.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import '../domain/enhancement_model.dart';
import '../domain/enhancement_style.dart';
import '../domain/model_tensor.dart';

EnhancementModel createEnhancementModel() =>
    // 套件支援網頁，但需要另外載入約十多 MB 的執行環境，目前不提供。
    kIsWeb ? const UnsupportedEnhancementModel() : OnnxEnhancementModel();

/// 以 ONNX Runtime 執行，推論在原生端的背景執行緒進行。
class OnnxEnhancementModel implements EnhancementModel {
  final _runtime = OnnxRuntime();
  OrtSession? _session;
  EnhancementStyle? _loaded;

  @override
  bool get isSupported => true;

  /// 只保留最近使用的一個模型，切換時釋放前一個。
  Future<OrtSession> _sessionFor(EnhancementStyle style) async {
    final current = _session;
    if (current != null && _loaded == style) return current;
    await dispose();
    final session = await _runtime.createSessionFromAsset(style.assetPath);
    _session = session;
    _loaded = style;
    return session;
  }

  @override
  Future<List<double>> run(EnhancementStyle style, Float32List input) async {
    final session = await _sessionFor(style);
    final tensor = await OrtValue.fromList(input, ModelTensor.shape);
    var outputs = const <String, OrtValue>{};
    try {
      outputs = await session.run({session.inputNames.first: tensor});
      final values = await outputs[session.outputNames.first]!
          .asFlattenedList();
      return values is Float32List ? values : values.cast<double>();
    } finally {
      await tensor.dispose();
      for (final value in outputs.values) {
        await value.dispose();
      }
    }
  }

  @override
  Future<void> dispose() async {
    final session = _session;
    _session = null;
    _loaded = null;
    await session?.close();
  }
}

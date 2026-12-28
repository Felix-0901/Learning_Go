import 'dart:typed_data';

import 'enhancement_style.dart';

/// 執行強化模型的邊界：輸入與輸出都是 ModelTensor 格式。
abstract interface class EnhancementModel {
  /// 此平台能否執行。
  bool get isSupported;

  Future<List<double>> run(EnhancementStyle style, Float32List input);

  Future<void> dispose();
}

class UnsupportedEnhancementModel implements EnhancementModel {
  const UnsupportedEnhancementModel();

  @override
  bool get isSupported => false;

  @override
  Future<List<double>> run(EnhancementStyle style, Float32List input) =>
      throw UnsupportedError('此平台不支援影像強化');

  @override
  Future<void> dispose() async {}
}

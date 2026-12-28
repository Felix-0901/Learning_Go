import 'dart:typed_data';

import 'package:learning_go/features/image_tool/domain/enhancement_model.dart';
import 'package:learning_go/features/image_tool/domain/enhancement_style.dart';
import 'package:learning_go/features/image_tool/domain/image_source_gateway.dart';

/// 以簡單的函式取代模型，輸入輸出仍走真正的張量格式。
class FakeEnhancementModel implements EnhancementModel {
  FakeEnhancementModel([this.transform = _identity]);

  static double _identity(double v) => v;

  double Function(double v) transform;
  Object? error;
  final List<EnhancementStyle> runs = [];

  @override
  bool isSupported = true;

  @override
  Future<List<double>> run(EnhancementStyle style, Float32List input) async {
    runs.add(style);
    if (error case final e?) throw e;
    return Float32List.fromList([for (final v in input) transform(v)]);
  }

  @override
  Future<void> dispose() async {}
}

class FakeImageSource implements ImageSourceGateway {
  String? nextPath;
  bool galleryAvailable = true;
  Object? galleryError;
  final List<String> exported = [];

  @override
  bool hasCamera = true;

  @override
  Future<String?> pickFromGallery() async => nextPath;

  @override
  Future<String?> takePhoto() async => nextPath;

  @override
  Future<String?> recoverLost() async => null;

  @override
  Future<bool> saveToGallery(String path) async {
    if (galleryError case final e?) throw e;
    if (galleryAvailable) exported.add(path);
    return galleryAvailable;
  }
}

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../domain/guided_transfer.dart';
import '../domain/raster.dart';

class ImageDecodeException implements Exception {
  const ImageDecodeException();
}

/// 影像的解碼、套用與編碼。運算量大的部分都在背景 isolate 執行。
abstract final class ImageCodec {
  /// 輸出的最長邊上限。4096 約為 1200 萬像素，再大會讓舊手機記憶體不足。
  static const maxEdge = 4096;

  /// 編輯畫面預覽用的最長邊。
  static const previewEdge = 1440;

  /// 以平台解碼器讀取，支援 HEIC，並已套用照片的 EXIF 方向。
  static Future<Raster> decode(Uint8List bytes, {required int maxEdge}) async {
    ui.Image? image;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (width, height) {
          final scale = maxEdge / math.max(width, height);
          if (scale >= 1) {
            return ui.TargetImageSize(width: width, height: height);
          }
          return ui.TargetImageSize(
            width: math.max(1, (width * scale).round()),
            height: math.max(1, (height * scale).round()),
          );
        },
      );
      image = (await codec.getNextFrame()).image;
      codec.dispose();
      final data = await image.toByteData();
      if (data == null) throw const ImageDecodeException();
      return Raster(
        image.width,
        image.height,
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } on ImageDecodeException {
      rethrow;
    } catch (_) {
      throw const ImageDecodeException();
    } finally {
      image?.dispose();
    }
  }

  static Future<RgbPlane> toPlane(Raster source, int size) =>
      Isolate.run(() => resample(source, size, size));

  /// 套用強化並編碼為 JPEG。
  static Future<Uint8List> render(
    Raster source,
    GuidedTransfer transfer, {
    double strength = 1,
    int quality = 95,
  }) => Isolate.run(() {
    final result = transfer.apply(source, strength: strength);
    return img.encodeJpg(
      img.Image.fromBytes(
        width: result.width,
        height: result.height,
        bytes: result.rgba.buffer,
        numChannels: 4,
      ),
      quality: quality,
    );
  });
}

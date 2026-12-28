import 'dart:typed_data';

import 'raster.dart';

/// 模型輸入輸出的張量格式：1×3×224×224，通道在前，數值 0–1。
///
/// 影像縮成 200×200 後，四周以鏡射補 12 像素。網路的卷積在邊界補零，
/// 會在外圍產生一圈明顯的暗框，補邊之後再裁掉就不會出現在結果裡。
abstract final class ModelTensor {
  static const size = 224;
  static const padding = 12;
  static const contentSize = size - padding * 2;
  static const shape = [1, 3, size, size];
  static const length = 3 * size * size;

  static Float32List encode(RgbPlane plane) {
    assert(plane.width == contentSize && plane.height == contentSize);
    final tensor = Float32List(length);
    for (var y = 0; y < size; y++) {
      final sy = _reflect(y - padding);
      for (var x = 0; x < size; x++) {
        final p = (sy * contentSize + _reflect(x - padding)) * 3;
        for (var c = 0; c < 3; c++) {
          tensor[(c * size + y) * size + x] = plane.data[p + c];
        }
      }
    }
    return tensor;
  }

  static RgbPlane decode(List<double> tensor) {
    if (tensor.length != length) {
      throw FormatException('模型輸出長度 ${tensor.length}，預期 $length');
    }
    final plane = RgbPlane.zero(contentSize, contentSize);
    var o = 0;
    for (var y = padding; y < size - padding; y++) {
      for (var x = padding; x < size - padding; x++) {
        for (var c = 0; c < 3; c++) {
          plane.data[o++] = tensor[(c * size + y) * size + x];
        }
      }
    }
    return plane;
  }

  /// 鏡射且不重複邊緣像素：-1 → 1，-2 → 2。
  static int _reflect(int i) {
    if (i < 0) return -i;
    if (i >= contentSize) return 2 * (contentSize - 1) - i;
    return i;
  }
}

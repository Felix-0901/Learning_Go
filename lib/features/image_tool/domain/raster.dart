import 'dart:math' as math;
import 'dart:typed_data';

/// 未壓縮的 RGBA 影像，每像素四個位元組。
class Raster {
  Raster(this.width, this.height, this.rgba)
    : assert(rgba.length == width * height * 4);

  final int width;
  final int height;
  final Uint8List rgba;

  double get meanLuminance {
    var sum = 0.0;
    for (var i = 0; i < rgba.length; i += 4) {
      sum += 0.2126 * rgba[i] + 0.7152 * rgba[i + 1] + 0.0722 * rgba[i + 2];
    }
    return sum / (width * height);
  }
}

/// 浮點 RGB 平面，交錯排列（r, g, b, r, g, b, …），數值範圍 0–1。
class RgbPlane {
  RgbPlane(this.width, this.height, this.data)
    : assert(data.length == width * height * 3);

  RgbPlane.zero(int width, int height)
    : this(width, height, Float32List(width * height * 3));

  final int width;
  final int height;
  final Float32List data;
}

/// 縮放成指定大小並轉為 0–1 浮點數。縮小時以涵蓋面積平均，避免鋸齒與雜訊。
RgbPlane resample(Raster source, int width, int height) {
  final columns = _Kernel(source.width, width);
  final rows = _Kernel(source.height, height);

  // 先橫向縮放需要用到的每一列，再縱向合併。
  final horizontal = Float32List(width * source.height * 3);
  for (var y = 0; y < source.height; y++) {
    final row = y * source.width * 4;
    for (var x = 0; x < width; x++) {
      var r = 0.0, g = 0.0, b = 0.0;
      final first = columns.first[x];
      final weights = columns.weights[x];
      for (var k = 0; k < weights.length; k++) {
        final p = row + (first + k) * 4;
        final w = weights[k];
        r += source.rgba[p] * w;
        g += source.rgba[p + 1] * w;
        b += source.rgba[p + 2] * w;
      }
      final o = (y * width + x) * 3;
      horizontal[o] = r / 255;
      horizontal[o + 1] = g / 255;
      horizontal[o + 2] = b / 255;
    }
  }

  final result = RgbPlane.zero(width, height);
  for (var y = 0; y < height; y++) {
    final first = rows.first[y];
    final weights = rows.weights[y];
    for (var k = 0; k < weights.length; k++) {
      final w = weights[k];
      var p = (first + k) * width * 3;
      var o = y * width * 3;
      for (var i = 0; i < width * 3; i++) {
        result.data[o++] += horizontal[p++] * w;
      }
    }
  }
  return result;
}

/// 一個軸上，每個輸出位置要取哪些來源像素、各占多少權重。
class _Kernel {
  _Kernel(int source, int target)
    : first = List.filled(target, 0),
      weights = List.filled(target, const []) {
    final scale = source / target;
    // 三角形濾波；放大時半徑至少為 1，等同雙線性內插。
    final radius = math.max(1.0, scale);
    for (var i = 0; i < target; i++) {
      final centre = (i + 0.5) * scale - 0.5;
      final from = math.max(0, (centre - radius).ceil());
      final to = math.min(source - 1, (centre + radius).floor());
      final w = <double>[
        for (var s = from; s <= to; s++)
          math.max(0.0, 1 - (s - centre).abs() / radius),
      ];
      final total = w.fold(0.0, (a, b) => a + b);
      first[i] = from;
      weights[i] = [for (final v in w) v / total];
    }
  }

  final List<int> first;
  final List<List<double>> weights;
}

import 'dart:typed_data';

import 'raster.dart';

/// 把低解析度的模型輸出轉移到原始解析度。
///
/// 模型固定吃 224×224，直接把輸出放大會失去所有細節。這裡改為在低解析度上，
/// 對每個位置擬合一組線性關係 `輸出 ≈ a × 輸入 + b`（fast guided filter），
/// 再把平滑的 a、b 放大後套用到原圖：色調與明暗來自模型，細節來自原圖。
class GuidedTransfer {
  GuidedTransfer._(this.size, this._a, this._b);

  /// 由同一張低解析度影像的模型輸入 [guide] 與輸出 [target] 擬合。
  factory GuidedTransfer.fit(RgbPlane guide, RgbPlane target) {
    assert(guide.width == guide.height);
    assert(guide.width == target.width && guide.height == target.height);
    final n = guide.width;
    final length = guide.data.length;
    final x = guide.data;
    final y = target.data;

    final xy = Float32List(length);
    final xx = Float32List(length);
    for (var i = 0; i < length; i++) {
      xy[i] = x[i] * y[i];
      xx[i] = x[i] * x[i];
    }
    final meanX = _boxBlur(x, n);
    final meanY = _boxBlur(y, n);
    final meanXY = _boxBlur(xy, n);
    final meanXX = _boxBlur(xx, n);

    final a = Float32List(length);
    final b = Float32List(length);
    for (var i = 0; i < length; i++) {
      final covariance = meanXY[i] - meanX[i] * meanY[i];
      final variance = meanXX[i] - meanX[i] * meanX[i];
      // 平坦區域沒有斜率可言，讓它趨近 1（只平移、不改變對比）。
      a[i] = (covariance + _epsilon) / (variance + _epsilon);
      b[i] = meanY[i] - a[i] * meanX[i];
    }
    return GuidedTransfer._(n, _boxBlur(a, n), _boxBlur(b, n));
  }

  static const _radius = 4;
  static const _epsilon = 0.01;

  final int size;
  final Float32List _a;
  final Float32List _b;

  /// 套用到任意解析度的影像，回傳新的影像。
  ///
  /// [strength] 為 0 時等於原圖，1 時為完整效果。
  Raster apply(Raster source, {double strength = 1}) {
    final width = source.width;
    final height = source.height;
    final input = source.rgba;
    final output = Uint8List(input.length);

    // 每一欄對應到係數圖的左右兩點與內插比例，只算一次。
    final left = Int32List(width);
    final right = Int32List(width);
    final mix = Float32List(width);
    for (var x = 0; x < width; x++) {
      final (lo, hi, t) = _locate(x, width);
      left[x] = lo * 3;
      right[x] = hi * 3;
      mix[x] = t;
    }

    final rowA = Float32List(size * 3);
    final rowB = Float32List(size * 3);
    var p = 0;
    for (var y = 0; y < height; y++) {
      final (top, bottom, ty) = _locate(y, height);
      _mixRows(_a, top, bottom, ty, rowA);
      _mixRows(_b, top, bottom, ty, rowB);
      for (var x = 0; x < width; x++) {
        final l = left[x];
        final r = right[x];
        final t = mix[x];
        for (var c = 0; c < 3; c++) {
          final a = rowA[l + c] + (rowA[r + c] - rowA[l + c]) * t;
          final b = rowB[l + c] + (rowB[r + c] - rowB[l + c]) * t;
          final v = input[p + c].toDouble();
          final enhanced = a * v + b * 255;
          output[p + c] = _toByte(v + (enhanced - v) * strength);
        }
        output[p + 3] = input[p + 3];
        p += 4;
      }
    }
    return Raster(width, height, output);
  }

  (int, int, double) _locate(int index, int length) {
    final position = ((index + 0.5) * size / length - 0.5).clamp(
      0.0,
      size - 1.0,
    );
    final lo = position.floor();
    return (lo, lo + 1 < size ? lo + 1 : lo, position - lo);
  }

  void _mixRows(
    Float32List map,
    int top,
    int bottom,
    double t,
    Float32List out,
  ) {
    var p = top * size * 3;
    var q = bottom * size * 3;
    for (var i = 0; i < out.length; i++) {
      final v = map[p++];
      out[i] = v + (map[q++] - v) * t;
    }
  }

  static int _toByte(double v) => v <= 0 ? 0 : (v >= 255 ? 255 : v.round());

  /// 可分離的方框平均；超出邊界時重複邊緣像素。
  static Float32List _boxBlur(Float32List source, int n) {
    final temp = Float32List(source.length);
    final result = Float32List(source.length);
    _blurAxis(source, temp, n, step: 3, lineStep: n * 3);
    _blurAxis(temp, result, n, step: n * 3, lineStep: 3);
    return result;
  }

  static void _blurAxis(
    Float32List source,
    Float32List out,
    int n, {
    required int step,
    required int lineStep,
  }) {
    const window = 2 * _radius + 1;
    for (var line = 0; line < n; line++) {
      for (var c = 0; c < 3; c++) {
        final base = line * lineStep + c;
        double at(int i) => source[base + i.clamp(0, n - 1) * step];
        var sum = 0.0;
        for (var i = -_radius; i <= _radius; i++) {
          sum += at(i);
        }
        for (var i = 0; i < n; i++) {
          out[base + i * step] = sum / window;
          sum += at(i + _radius + 1) - at(i - _radius);
        }
      }
    }
  }
}

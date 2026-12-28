import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/image_tool/domain/enhancement_style.dart';
import 'package:learning_go/features/image_tool/domain/guided_transfer.dart';
import 'package:learning_go/features/image_tool/domain/model_tensor.dart';
import 'package:learning_go/features/image_tool/domain/raster.dart';

Raster paint(int w, int h, int Function(int x, int y, int c) value) {
  final rgba = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      for (var c = 0; c < 3; c++) {
        rgba[(y * w + x) * 4 + c] = value(x, y, c);
      }
      rgba[(y * w + x) * 4 + 3] = 255;
    }
  }
  return Raster(w, h, rgba);
}

/// 相鄰像素差的總和，用來衡量細節多寡。
double detail(Raster r) {
  var sum = 0.0;
  for (var y = 0; y < r.height; y++) {
    for (var x = 1; x < r.width; x++) {
      final p = (y * r.width + x) * 4;
      sum += (r.rgba[p] - r.rgba[p - 4]).abs();
    }
  }
  return sum;
}

void main() {
  const n = ModelTensor.contentSize;

  /// 平滑漸層疊上一像素寬的條紋；條紋縮小到 200 之後會消失。
  final photo = paint(
    800,
    600,
    (x, y, c) => (60 + 100 * x / 800 + 20 * c + (x.isEven ? 12 : -12)).round(),
  );
  final guide = resample(photo, n, n);

  RgbPlane mapGuide(double Function(double v) f) =>
      RgbPlane(n, n, Float32List.fromList([for (final v in guide.data) f(v)]));

  group('resample', () {
    test('純色縮放後不變', () {
      final plane = resample(paint(37, 91, (_, _, _) => 128), 10, 10);
      for (final v in plane.data) {
        expect(v, closeTo(128 / 255, 1e-5));
      }
    });

    test('縮小時取平均，不是只取其中一個像素', () {
      final stripes = paint(400, 400, (x, _, _) => x.isEven ? 0 : 255);
      final plane = resample(stripes, 20, 20);
      for (final v in plane.data) {
        expect(v, closeTo(0.5, 0.01));
      }
    });

    test('放大小圖不會超出原本的數值範圍', () {
      final plane = resample(paint(4, 4, (x, y, _) => (x + y) * 40), 50, 50);
      expect(plane.data.reduce(math.max), lessThanOrEqualTo(240 / 255 + 1e-6));
      expect(plane.data.reduce(math.min), greaterThanOrEqualTo(0));
    });
  });

  group('ModelTensor', () {
    test('編碼後解碼得到原本的內容', () {
      final decoded = ModelTensor.decode(ModelTensor.encode(guide));
      expect(decoded.data, guide.data);
    });

    test('通道在前，補邊為鏡射', () {
      final tensor = ModelTensor.encode(guide);
      const size = ModelTensor.size;
      const pad = ModelTensor.padding;
      double at(int c, int x, int y) => tensor[(c * size + y) * size + x];
      expect(at(1, pad, pad), guide.data[1]);
      // 邊界外第一格等於邊界內第二格。
      expect(at(0, pad - 1, 50), at(0, pad + 1, 50));
      expect(at(2, 60, size - pad), at(2, 60, size - pad - 2));
    });

    test('輸出長度不對時明確報錯', () {
      expect(() => ModelTensor.decode(Float32List(10)), throwsFormatException);
    });
  });

  group('GuidedTransfer', () {
    test('模型沒有改變時輸出等於原圖', () {
      final result = GuidedTransfer.fit(guide, guide).apply(photo);
      for (var i = 0; i < photo.rgba.length; i += 97) {
        expect(result.rgba[i], closeTo(photo.rgba[i], 1));
      }
    });

    test('套用模型的明暗變化，同時保留原解析度的細節', () {
      final transfer = GuidedTransfer.fit(
        guide,
        mapGuide((v) => v * 0.9 + 0.2),
      );
      final result = transfer.apply(photo);

      final expected = photo.meanLuminance * 0.9 + 0.2 * 255;
      expect(result.meanLuminance, closeTo(expected, 3));
      // 直接放大 200×200 的結果，條紋會全部消失。
      expect(detail(result), greaterThan(detail(photo) * 0.8));
    });

    test('強度在原圖與完整效果之間線性變化', () {
      final transfer = GuidedTransfer.fit(guide, mapGuide((v) => v + 0.2));
      final none = transfer.apply(photo, strength: 0);
      final half = transfer.apply(photo, strength: 0.5);
      final full = transfer.apply(photo);
      expect(none.rgba, photo.rgba);
      expect(
        half.meanLuminance,
        closeTo((photo.meanLuminance + full.meanLuminance) / 2, 1),
      );
    });

    test('超出範圍時截在 0 到 255，透明度不變', () {
      final bright = GuidedTransfer.fit(guide, mapGuide((v) => v + 1));
      final result = bright.apply(photo);
      expect(result.rgba.every((v) => v == 255), isTrue);
    });

    test('比係數圖還小的影像也能處理', () {
      final tiny = paint(3, 2, (x, y, _) => 100 + x * 10);
      final plane = resample(tiny, n, n);
      final result = GuidedTransfer.fit(plane, plane).apply(tiny);
      expect(result.width, 3);
      expect(result.rgba[0], closeTo(100, 1));
    });
  });

  test('只有昏暗的照片才建議大幅提亮', () {
    expect(EnhancementStyle.suggestedFor(30), EnhancementStyle.radical);
    expect(EnhancementStyle.suggestedFor(120), EnhancementStyle.medium);
  });
}

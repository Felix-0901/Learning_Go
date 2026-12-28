import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:learning_go/core/files/app_files.dart';
import 'package:learning_go/features/image_tool/data/image_codec.dart';
import 'package:learning_go/features/image_tool/data/image_library.dart';
import 'package:learning_go/features/image_tool/data/onnx_enhancement_model.dart';
import 'package:learning_go/features/image_tool/domain/enhancement_style.dart';
import 'package:learning_go/features/image_tool/domain/image_source_gateway.dart';
import 'package:learning_go/features/image_tool/domain/raster.dart';
import 'package:learning_go/features/image_tool/state/image_tool_controller.dart';

/// 以真正的 ONNX 模型跑完整流程，需要在有原生執行環境的平台上執行：
///
///     xvfb-run -a flutter test integration_test -d linux
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late File photo;
  late Raster original;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('enhance');
    // 昏暗的漸層加上細條紋，用來檢查提亮與細節。
    final image = img.Image(width: 900, height: 600);
    for (final p in image) {
      final base = 18 + 40 * p.x / 900 + 14 * math.sin(p.y / 60);
      final v = (base + (p.x % 4 < 2 ? 8 : -8)).clamp(0, 255);
      p.setRgb(v, v * 0.92, v * 0.8);
    }
    photo = File('${root.path}/photo.png');
    await photo.writeAsBytes(img.encodePng(image));
    original = await ImageCodec.decode(
      await photo.readAsBytes(),
      maxEdge: ImageCodec.maxEdge,
    );
  });
  tearDownAll(() => root.delete(recursive: true));

  for (final style in EnhancementStyle.values) {
    testWidgets('${style.label}：完整流程', (tester) async {
      final library = ImageLibrary(
        originals: AppFolder('originals', root: () async => root),
        processed: AppFolder('processed', root: () async => root),
      );
      final tool = ImageToolController(
        model: createEnhancementModel(),
        source: const _NoGallery(),
        library: library,
      );
      addTearDown(tool.dispose);

      await tool.open(photo);
      expect(tool.style, EnhancementStyle.radical, reason: '昏暗的照片建議提亮');
      tool.selectStyle(style);
      final watch = Stopwatch()..start();
      await tool.enhance();
      expect(tool.error, isNull);
      // ignore: avoid_print
      print('${style.id}: ${watch.elapsedMilliseconds} ms');

      expect(await tool.save(), SaveOutcome.libraryOnly);
      final entry = (await library.list()).firstWhere((e) => e.style == style);
      final result = await ImageCodec.decode(
        await entry.enhanced!.readAsBytes(),
        maxEdge: ImageCodec.maxEdge,
      );
      expect((result.width, result.height), (900, 600));
      expect(_detail(result), greaterThan(_detail(original) * 0.6));
      final gain = result.meanLuminance / original.meanLuminance;
      if (style == EnhancementStyle.radical) {
        expect(gain, greaterThan(1.5));
      } else {
        expect(gain, inInclusiveRange(0.6, 1.4));
      }
    });
  }
}

double _detail(Raster r) {
  var sum = 0.0;
  for (var y = 0; y < r.height; y += 5) {
    for (var x = 2; x < r.width; x++) {
      final p = (y * r.width + x) * 4;
      sum += (r.rgba[p] - r.rgba[p - 8]).abs();
    }
  }
  return sum;
}

class _NoGallery implements ImageSourceGateway {
  const _NoGallery();

  @override
  bool get hasCamera => false;
  @override
  Future<String?> pickFromGallery() async => null;
  @override
  Future<String?> takePhoto() async => null;
  @override
  Future<String?> recoverLost() async => null;
  @override
  Future<bool> saveToGallery(String path) async => false;
}

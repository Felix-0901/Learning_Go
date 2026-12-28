import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:learning_go/core/files/app_files.dart';
import 'package:learning_go/features/image_tool/data/image_codec.dart';
import 'package:learning_go/features/image_tool/data/image_library.dart';
import 'package:learning_go/features/image_tool/domain/enhancement_style.dart';
import 'package:learning_go/features/image_tool/state/image_tool_controller.dart';

import '../support/fake_image_tool.dart';
import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late ImageLibrary library;
  late FakeEnhancementModel model;
  late FakeImageSource source;
  late ImageToolController tool;
  late FakeClock clock;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('image_tool');
    clock = FakeClock(DateTime(2026, 3, 9));
    library = ImageLibrary(
      originals: AppFolder('originals', root: () async => root),
      processed: AppFolder('processed', root: () async => root),
      clock: clock.call,
    );
    model = FakeEnhancementModel((v) => v + 0.2);
    source = FakeImageSource();
    tool = ImageToolController(model: model, source: source, library: library);
    addTearDown(tool.dispose);
  });
  tearDown(() => root.delete(recursive: true));

  Future<File> photo({
    int width = 320,
    int height = 200,
    int level = 100,
    int orientation = 1,
  }) async {
    final image = img.Image(width: width, height: height)
      ..clear(img.ColorRgb8(level, level, level));
    image.exif.imageIfd.orientation = orientation;
    final file = File('${root.path}/photo.jpg');
    await file.writeAsBytes(img.encodeJpg(image));
    return file;
  }

  Future<img.Image> decode(File file) async =>
      img.decodeImage(await file.readAsBytes())!;

  test('從選圖到存檔', () async {
    source.nextPath = (await photo()).path;
    await tool.pickFromGallery();
    expect(tool.state, isA<ImageReady>());

    tool.selectStyle(EnhancementStyle.conservative);
    await tool.enhance();
    expect(tool.state, isA<Enhanced>());
    expect(model.runs, [EnhancementStyle.conservative]);

    expect(await tool.save(), SaveOutcome.gallery);
    final entry = (await library.list()).single;
    expect(entry.style, EnhancementStyle.conservative);
    expect(entry.original, isNotNull);
    expect(source.exported, [entry.enhanced!.path]);

    final output = await decode(entry.enhanced!);
    expect((output.width, output.height), (320, 200));
    expect(output.getPixel(160, 100).r, closeTo(100 + 0.2 * 255, 4));
  });

  test('直向拍攝的照片依 EXIF 轉正，比例不變形', () async {
    // 感光元件輸出 320×200，方向標記要求轉 90 度，實際應為 200×320。
    await tool.open(await photo(orientation: 6));
    expect(
      (tool.state as ImageReady).photo.aspectRatio,
      closeTo(200 / 320, 1e-6),
    );
    await tool.enhance();
    await tool.save();
    final output = await decode((await library.list()).single.enhanced!);
    expect((output.width, output.height), (200, 320));
  });

  test('儲存時套用目前的強度', () async {
    await tool.open(await photo());
    await tool.enhance();
    tool.setStrength(0.5);
    await tool.save();
    final output = await decode((await library.list()).single.enhanced!);
    expect(output.getPixel(160, 100).r, closeTo(100 + 0.1 * 255, 4));
  });

  test('超過上限的照片等比例縮小', () async {
    final bytes = await (await photo(width: 900, height: 300)).readAsBytes();
    final raster = await ImageCodec.decode(bytes, maxEdge: 300);
    expect((raster.width, raster.height), (300, 100));
  });

  test('昏暗的照片預選「激進」', () async {
    await tool.open(await photo(level: 20));
    expect(tool.style, EnhancementStyle.radical);
  });

  test('模型失敗時回到選擇風格並說明', () async {
    await tool.open(await photo());
    model.error = StateError('ort');
    await tool.enhance();
    expect(tool.state, isA<ImageReady>());
    expect(tool.error, isNotNull);
  });

  test('不是影像的檔案', () async {
    final file = File('${root.path}/note.jpg');
    await file.writeAsString('hello');
    await tool.open(file);
    expect(tool.state, isA<NoImage>());
    expect(tool.error, contains('JPEG'));
  });

  test('相簿寫入失敗時仍保留在影像庫', () async {
    await tool.open(await photo());
    await tool.enhance();
    source.galleryError = StateError('denied');
    expect(await tool.save(), SaveOutcome.libraryOnly);
    expect(await library.list(), hasLength(1));
  });

  group('ImageLibrary', () {
    test('同一張原圖換風格再存，不會重複保存原圖', () async {
      await tool.open(await photo());
      await tool.enhance();
      await tool.save();

      final original = (await library.list()).single.original!;
      await tool.open(original);
      tool.selectStyle(EnhancementStyle.radical);
      await tool.enhance();
      await tool.save();

      final entries = await library.list();
      expect(entries, hasLength(2));
      expect(entries.map((e) => e.original!.path).toSet(), hasLength(1));

      // 仍有另一個結果用到原圖時，刪除其中一個不影響原圖。
      await library.delete(entries.first);
      expect(original.existsSync(), isTrue);
      await library.delete((await library.list()).single);
      expect(original.existsSync(), isFalse);
      expect(await library.list(), isEmpty);
    });

    test('舊版沒有配對的檔案各自列出', () async {
      final originals = AppFolder('originals', root: () async => root);
      final processed = AppFolder('processed', root: () async => root);
      await (await originals.file('img_100.jpg')).writeAsString('x');
      await (await processed.file('img_200.png')).writeAsString('x');
      await (await processed.file('note.txt')).writeAsString('x');
      final entries = await library.list();
      expect(entries, hasLength(2));
      expect(entries.where((e) => e.enhanced == null), hasLength(1));
      expect(entries.every((e) => e.style == null), isTrue);
    });
  });
}

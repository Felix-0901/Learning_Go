import 'dart:io';
import 'dart:typed_data';

import '../../../core/files/app_files.dart';
import '../../../core/utils/dates.dart';
import '../domain/enhancement_style.dart';

/// 影像庫的一筆：原圖與強化結果。舊版的兩者沒有配對，會各自成為一筆。
class LibraryImage {
  const LibraryImage({
    required this.id,
    required this.modified,
    this.original,
    this.enhanced,
    this.style,
  });

  final String id;
  final DateTime modified;
  final File? original;
  final File? enhanced;
  final EnhancementStyle? style;

  /// 清單縮圖優先顯示強化後的版本。
  File get cover => enhanced ?? original!;
}

/// 以檔案系統為準的影像庫，不另外維護索引。
///
/// 檔名規則：原圖 `img_<時間>.<副檔名>`，結果 `img_<時間>__<風格>.jpg`，
/// 雙底線前的部分相同就是同一組。
class ImageLibrary {
  ImageLibrary({
    AppFolder? originals,
    AppFolder? processed,
    this._clock = DateTime.now,
  }) : _originals = originals ?? AppFolder('originals'),
       _processed = processed ?? AppFolder('processed');

  static const _separator = '__';
  static const _imageExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.bmp',
    '.gif',
    '.heic',
  };

  final AppFolder _originals;
  final AppFolder _processed;
  final Clock _clock;

  Future<List<LibraryImage>> list() async {
    final originals = {
      for (final file in await _imagesIn(_originals)) _idOf(file.path): file,
    };
    final entries = <LibraryImage>[];
    final paired = <String>{};
    for (final file in await _imagesIn(_processed)) {
      final id = _idOf(file.path);
      paired.add(id);
      entries.add(
        LibraryImage(
          id: baseName(file.path),
          modified: await file.lastModified(),
          original: originals[id],
          enhanced: file,
          style: _styleOf(file.path),
        ),
      );
    }
    for (final MapEntry(key: id, value: file) in originals.entries) {
      if (paired.contains(id)) continue;
      entries.add(
        LibraryImage(
          id: baseName(file.path),
          modified: await file.lastModified(),
          original: file,
        ),
      );
    }
    return entries..sort((a, b) => b.modified.compareTo(a.modified));
  }

  /// 存入一組。來源已經在影像庫裡時不重複存一份原圖。
  Future<LibraryImage> save({
    required File source,
    required Uint8List enhanced,
    required EnhancementStyle style,
  }) async {
    final managed = await _originals.file(baseName(source.path));
    final File original;
    if (managed.absolute.path == source.absolute.path) {
      original = managed;
    } else {
      final extension = extensionOf(source.path);
      final name =
          'img_${_clock().millisecondsSinceEpoch}'
          '${extension.isEmpty ? '.jpg' : extension}';
      original = await source.copy((await _originals.file(name)).path);
    }
    final output = await _processed.file(
      '${_idOf(original.path)}$_separator${style.id}.jpg',
    );
    await output.writeAsBytes(enhanced, flush: true);
    // 同名檔案覆寫後，畫面上的快取仍是舊內容。
    return LibraryImage(
      id: baseName(output.path),
      modified: await output.lastModified(),
      original: original,
      enhanced: output,
      style: style,
    );
  }

  /// 刪除結果；沒有其他結果用到同一張原圖時，原圖也一併刪除。
  Future<void> delete(LibraryImage entry) async {
    final enhanced = entry.enhanced;
    if (enhanced != null) await _processed.delete(baseName(enhanced.path));
    final original = entry.original;
    if (original == null) return;
    final id = _idOf(original.path);
    final stillUsed = (await _imagesIn(_processed))
        .any((f) => _idOf(f.path) == id);
    if (!stillUsed) await _originals.delete(baseName(original.path));
  }

  static Future<List<File>> _imagesIn(AppFolder folder) async => [
    for (final file in await folder.list())
      if (_imageExtensions.contains(extensionOf(file.path))) file,
  ];

  static String _idOf(String path) {
    final name = baseName(path);
    final stem = name.substring(0, name.length - extensionOf(name).length);
    return stem.split(_separator).first;
  }

  static EnhancementStyle? _styleOf(String path) {
    final name = baseName(path);
    final stem = name.substring(0, name.length - extensionOf(name).length);
    final parts = stem.split(_separator);
    return parts.length < 2 ? null : EnhancementStyle.byId(parts[1]);
  }
}

import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// App 文件目錄下的一個子資料夾，以檔名存取。
///
/// 儲存資料只記檔名、不記絕對路徑：iOS 每次更新 App 都會換一個容器路徑，
/// 記絕對路徑的話更新後就找不到檔案。
class AppFolder {
  AppFolder(this.name, {this._root = getApplicationDocumentsDirectory});

  final String name;
  final Future<Directory> Function() _root;

  Future<Directory> _directory() async {
    final root = await _root();
    return Directory('${root.path}${Platform.pathSeparator}$name')
        .create(recursive: true);
  }

  Future<File> file(String fileName) async =>
      File('${(await _directory()).path}${Platform.pathSeparator}$fileName');

  /// 所有檔案，新的在前。
  Future<List<File>> list() async {
    final entries = <(File, DateTime)>[];
    await for (final entity in (await _directory()).list()) {
      if (entity is File) entries.add((entity, await entity.lastModified()));
    }
    entries.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final (file, _) in entries) file];
  }

  Future<void> delete(String fileName) async {
    final target = await file(fileName);
    if (await target.exists()) await target.delete();
  }
}

/// 路徑的最後一段，同時接受 `/` 與 `\`。
String baseName(String path) => path.split(RegExp(r'[/\\]')).last;

/// 副檔名（含點、小寫），沒有則為空字串。
String extensionOf(String path) {
  final name = baseName(path);
  final dot = name.lastIndexOf('.');
  return dot <= 0 ? '' : name.substring(dot).toLowerCase();
}

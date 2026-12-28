import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/app/demo_data.dart';
import 'package:learning_go/core/storage/key_value_store.dart';
import 'package:learning_go/features/settings/domain/backup.dart';

void main() {
  final now = DateTime(2026, 3, 9, 14, 30);

  test('匯出後還原，任務與紀錄完全一致', () async {
    final source = demoStore(now);
    final backup = Backup.parse(await Backup.export(source, now));
    expect(backup.summary.homeworks, 5);
    expect(backup.summary.exportedAt, now);

    final target = MemoryStore({'todos': '[]', 'cfg': '{}'});
    await backup.restore(target);
    for (final key in ['todos', 'homeworks', 'timerDaily', 'cfg', 'settings']) {
      expect(jsonDecode(target.data[key]!), jsonDecode(source.data[key]!));
    }
  });

  test('備份裡沒有的項目會清空，不會混到舊資料', () async {
    final backup = Backup.parse(await Backup.export(MemoryStore(), now));
    final target = MemoryStore({'todos': '[{"id":"old"}]'});
    await backup.restore(target);
    expect(target.data, isEmpty);
  });

  group('拒絕無效的檔案', () {
    String file(Object? data, {int version = 1}) => jsonEncode({
      'format': 'learninggo-backup',
      'version': version,
      'data': data,
    });

    for (final (name, content) in [
      ('不是 JSON', 'hello'),
      ('其他程式的 JSON', '{"format":"other"}'),
      ('較新的版本', file(<String, Object>{}, version: 99)),
      (
        '任一筆損壞',
        file({
          'todos': [
            {'id': 't'},
          ],
        }),
      ),
      ('設定型別錯誤', file({'cfg': <Object>[]})),
    ]) {
      test(name, () {
        expect(
          () => Backup.parse(content),
          throwsA(isA<BackupFormatException>()),
        );
      });
    }
  });
}

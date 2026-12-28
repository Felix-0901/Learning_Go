import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/tasks/domain/study_task.dart';
import 'package:learning_go/features/tasks/state/tasks_controller.dart';

import '../support/fakes.dart';

void main() {
  final clock = FakeClock(DateTime(2026, 3, 9, 14, 30));
  final todo = TodoTask(
    id: 't1',
    title: '背單字',
    note: '',
    due: DateTime(2026, 3, 9),
  );
  final homework = HomeworkTask(
    id: 'h1',
    title: '線代作業',
    note: '',
    due: DateTime(2026, 3, 12),
  );

  test('待辦與作業分別寫入舊版沿用的鍵', () async {
    final (:json, :raw) = memoryStore();
    final tasks = TasksController(json, clock: clock.call);
    await tasks.save(todo);
    await tasks.save(homework);

    expect((jsonDecode(raw.data['todos']!) as List).single['id'], 't1');
    expect((jsonDecode(raw.data['homeworks']!) as List).single['id'], 'h1');
  });

  test('重新載入後內容一致', () async {
    final (:json, raw: _) = memoryStore();
    final first = TasksController(json, clock: clock.call);
    await first.save(todo);
    await first.setDone('t1', true);

    final second = TasksController(json, clock: clock.call);
    await second.load();
    expect(second.byId('t1')!.doneAt, clock.now);
  });

  test('完成可以取消', () async {
    final tasks = TasksController(memoryStore().json, clock: clock.call);
    await tasks.save(homework);
    await tasks.setDone('h1', true);
    expect(tasks.byId('h1')!.isDone, isTrue);
    await tasks.setDone('h1', false);
    expect(tasks.byId('h1')!.isDone, isFalse);
  });

  test('刪除後可以用回傳值復原', () async {
    final tasks = TasksController(memoryStore().json, clock: clock.call);
    await tasks.save(todo);
    final removed = await tasks.remove('t1');
    expect(tasks.all, isEmpty);
    await tasks.save(removed!);
    expect(tasks.byId('t1'), isNotNull);
    expect(await tasks.remove('missing'), isNull);
  });

  test('先更新畫面再寫入儲存', () {
    final tasks = TasksController(memoryStore().json, clock: clock.call);
    var notified = false;
    tasks.addListener(() => notified = tasks.byId('t1') != null);
    tasks.save(todo); // 刻意不等待
    expect(notified, isTrue);
  });
}

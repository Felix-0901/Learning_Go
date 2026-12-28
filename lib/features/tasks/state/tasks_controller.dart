import 'package:flutter/foundation.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/storage/json_store.dart';
import '../../../core/utils/dates.dart';
import '../domain/study_task.dart';

/// 待辦與作業的唯一資料來源。
///
/// 每個操作先更新記憶體並通知畫面，再寫入儲存，勾選才不會等待磁碟。
class TasksController extends ChangeNotifier {
  TasksController(this._store, {this._clock = DateTime.now});

  final JsonStore _store;
  final Clock _clock;

  List<TodoTask> _todos = [];
  List<HomeworkTask> _homeworks = [];

  List<TodoTask> get todos => List.unmodifiable(_todos);
  List<HomeworkTask> get homeworks => List.unmodifiable(_homeworks);
  Iterable<StudyTask> get all => [..._homeworks, ..._todos];

  Future<void> load() async {
    _todos = await _store.readList(StorageKeys.todos, TodoTask.fromJson);
    _homeworks = await _store.readList(
      StorageKeys.homeworks,
      HomeworkTask.fromJson,
    );
    notifyListeners();
  }

  StudyTask? byId(String id) {
    for (final task in all) {
      if (task.id == id) return task;
    }
    return null;
  }

  /// 新增，或以相同 ID 覆寫。
  Future<void> save(StudyTask task) {
    switch (task) {
      case TodoTask():
        _todos = _upsert(_todos, task);
      case HomeworkTask():
        _homeworks = _upsert(_homeworks, task);
    }
    return _commit(task.kind);
  }

  Future<void> setDone(String id, bool done) async {
    final task = byId(id);
    if (task == null || task.isDone == done) return;
    await save(task.withDone(done ? _clock() : null));
  }

  /// 刪除並回傳被刪除的項目，供「復原」使用 [save] 放回。
  Future<StudyTask?> remove(String id) async {
    final task = byId(id);
    if (task == null) return null;
    switch (task) {
      case TodoTask():
        _todos = [..._todos.where((t) => t.id != id)];
      case HomeworkTask():
        _homeworks = [..._homeworks.where((t) => t.id != id)];
    }
    await _commit(task.kind);
    return task;
  }

  static List<T> _upsert<T extends StudyTask>(List<T> items, T task) {
    final next = [...items];
    final index = next.indexWhere((t) => t.id == task.id);
    if (index >= 0) {
      next[index] = task;
    } else {
      next.add(task);
    }
    return next;
  }

  Future<void> _commit(TaskKind kind) {
    notifyListeners();
    return switch (kind) {
      TaskKind.todo => _store.write(StorageKeys.todos, [
        for (final t in _todos) t.toJson(),
      ]),
      TaskKind.homework => _store.write(StorageKeys.homeworks, [
        for (final t in _homeworks) t.toJson(),
      ]),
    };
  }
}

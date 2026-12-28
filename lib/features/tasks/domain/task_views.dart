import '../../../core/utils/dates.dart';
import 'study_task.dart';

/// 任務頁的時間分組，順序即顯示順序。
enum TaskBucket {
  overdue('逾期'),
  today('今天'),
  tomorrow('明天'),
  thisWeek('七天內'),
  later('之後');

  const TaskBucket(this.label);

  final String label;

  static TaskBucket of(StudyTask task, DateTime now) {
    if (task.isOverdue(now)) return overdue;
    final days = now.daysUntil(task.due);
    return switch (days) {
      <= 0 => today,
      1 => tomorrow,
      <= 7 => thisWeek,
      _ => later,
    };
  }
}

/// 未完成項目依時間分組，組內依截止時刻排序；空的組不會出現。
Map<TaskBucket, List<StudyTask>> groupOpenTasks(
  Iterable<StudyTask> tasks,
  DateTime now,
) {
  final open = tasks.where((t) => !t.isDone).toList()
    ..sort(StudyTask.compareByDeadline);
  final groups = <TaskBucket, List<StudyTask>>{};
  for (final bucket in TaskBucket.values) {
    final items = [
      for (final t in open)
        if (TaskBucket.of(t, now) == bucket) t,
    ];
    if (items.isNotEmpty) groups[bucket] = items;
  }
  return groups;
}

/// 已完成項目，最近完成的在前。
List<StudyTask> completedTasks(Iterable<StudyTask> tasks) =>
    tasks.where((t) => t.isDone).toList()
      ..sort((a, b) => b.doneAt!.compareTo(a.doneAt!));

/// 首頁「今天」所需的資料。
class TodayAgenda {
  TodayAgenda._({
    required this.open,
    required this.done,
    required this.nextHomework,
    required this.upcomingTodos,
  });

  factory TodayAgenda.from(Iterable<StudyTask> tasks, DateTime now) {
    final open = <StudyTask>[];
    final done = <StudyTask>[];
    final homework = <HomeworkTask>[];
    final todos = <TodoTask>[];

    for (final task in tasks) {
      if (task.isDone) {
        // 今天到期或今天補完的都算進今天的進度。
        if (task.isDueOn(now) || task.doneAt!.isSameDay(now)) done.add(task);
      } else if (task.isDueOn(now) || task.isOverdue(now)) {
        open.add(task);
      } else {
        switch (task) {
          case HomeworkTask():
            homework.add(task);
          case TodoTask():
            todos.add(task);
        }
      }
    }
    open.sort(StudyTask.compareByDeadline);
    done.sort((a, b) => b.doneAt!.compareTo(a.doneAt!));
    homework.sort(StudyTask.compareByDeadline);
    todos.sort(StudyTask.compareByDeadline);
    return TodayAgenda._(
      open: open,
      done: done,
      nextHomework: homework,
      upcomingTodos: todos,
    );
  }

  /// 今天到期與逾期的未完成項目。
  final List<StudyTask> open;

  /// 今天到期且已完成，或今天補完的項目。
  final List<StudyTask> done;

  /// 今天以後的作業與待辦，由近到遠。
  final List<HomeworkTask> nextHomework;
  final List<TodoTask> upcomingTodos;

  int get total => open.length + done.length;

  double get progress => total == 0 ? 0 : done.length / total;
}

import '../../../core/storage/json_store.dart';
import '../../../core/utils/dates.dart';
import 'homework_reminder.dart';

enum TaskKind { todo, homework }

/// 待辦與作業的共同部分。兩者分開儲存（沿用舊版的兩個鍵），在畫面上則一起排序。
sealed class StudyTask {
  const StudyTask({
    required this.id,
    required this.title,
    required this.note,
    required this.due,
    this.doneAt,
  });

  final String id;
  final String title;
  final String note;

  /// 到期日。待辦只看日期；作業在 [HomeworkTask.hasDueTime] 為真時才看時間。
  final DateTime due;
  final DateTime? doneAt;

  TaskKind get kind;

  bool get isDone => doneAt != null;

  /// 真正的截止時刻。只有日期的項目到當天結束才算逾期。
  DateTime get deadline => due.addDays(1);

  bool isOverdue(DateTime now) => !isDone && !now.isBefore(deadline);

  bool isDueOn(DateTime day) => due.isSameDay(day);

  StudyTask withDone(DateTime? at);

  JsonMap toJson();

  static int compareByDeadline(StudyTask a, StudyTask b) {
    final byDeadline = a.deadline.compareTo(b.deadline);
    return byDeadline != 0 ? byDeadline : a.title.compareTo(b.title);
  }
}

final class TodoTask extends StudyTask {
  const TodoTask({
    required super.id,
    required super.title,
    required super.note,
    required super.due,
    super.doneAt,
  });

  factory TodoTask.fromJson(JsonMap json) => TodoTask(
    id: json['id'] as String,
    title: json['title'] as String,
    note: json['desc'] as String? ?? '',
    due: DateTime.parse(json['due'] as String),
    doneAt: asDateTime(json['doneAt']),
  );

  @override
  TaskKind get kind => TaskKind.todo;

  @override
  TodoTask withDone(DateTime? at) =>
      TodoTask(id: id, title: title, note: note, due: due, doneAt: at);

  @override
  JsonMap toJson() => {
    'id': id,
    'title': title,
    'desc': note,
    'due': due.toIso8601String(),
    'doneAt': ?doneAt?.toIso8601String(),
  };
}

final class HomeworkTask extends StudyTask {
  const HomeworkTask({
    required super.id,
    required super.title,
    required super.note,
    required super.due,
    super.doneAt,
    this.hasDueTime = false,
    this.reminder = const HomeworkReminder.none(),
    this.color,
  });

  factory HomeworkTask.fromJson(JsonMap json) => HomeworkTask(
    id: json['id'] as String,
    title: json['title'] as String,
    note: json['content'] as String? ?? '',
    due: DateTime.parse(json['due'] as String),
    doneAt: asDateTime(json['doneAt']),
    hasDueTime: json['hasDueTime'] == true,
    reminder: HomeworkReminder.fromJson(json),
    color: _parseColor(json['color']),
  );

  /// 舊版的 `due` 可能夾帶建立當下的時分，沒有這個旗標就只當成日期。
  final bool hasDueTime;
  final HomeworkReminder reminder;

  /// 使用者選的標籤色（ARGB），null 表示用預設的作業色。
  final int? color;

  @override
  TaskKind get kind => TaskKind.homework;

  @override
  DateTime get deadline => hasDueTime ? due : super.deadline;

  @override
  HomeworkTask withDone(DateTime? at) => HomeworkTask(
    id: id,
    title: title,
    note: note,
    due: due,
    doneAt: at,
    hasDueTime: hasDueTime,
    reminder: reminder,
    color: color,
  );

  @override
  JsonMap toJson() => {
    'id': id,
    'title': title,
    'content': note,
    'due': due.toIso8601String(),
    if (hasDueTime) 'hasDueTime': true,
    ...reminder.toJson(),
    'color': ?color?.toRadixString(16).padLeft(8, '0'),
    'doneAt': ?doneAt?.toIso8601String(),
  };

  static int? _parseColor(Object? raw) {
    if (raw is! String) return null;
    final hex = raw.replaceFirst('#', '').replaceFirst('0x', '');
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    return hex.length <= 6 ? 0xFF000000 | value : value;
  }
}

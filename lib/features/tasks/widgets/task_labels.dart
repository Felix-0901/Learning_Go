import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../domain/study_task.dart';

/// 作業可選的標籤色（ARGB）。舊資料裡的其他顏色仍會原樣顯示。
const homeworkTagColors = <int, String>{
  0xFFC8453B: '紅',
  0xFFD9822B: '橘',
  0xFFC79A1B: '黃',
  0xFF3F9D63: '綠',
  0xFF2A9D94: '藍綠',
  0xFF3B7DD8: '藍',
  0xFF8566C9: '紫',
  0xFFC9588F: '粉',
};

extension TaskPresentation on StudyTask {
  String get kindLabel => switch (kind) {
    TaskKind.todo => '待辦',
    TaskKind.homework => '作業',
  };

  /// 勾選框的顏色，用來分辨類型。
  Color tint(AppPalette palette) => switch (this) {
    TodoTask() => palette.todo,
    HomeworkTask(:final color) =>
      color == null ? palette.homework : Color(color),
  };

  String dueLabel(DateTime now) {
    if (isDone) return '${Formatters.relativeDay(doneAt!, now: now)}完成';
    if (isOverdue(now)) {
      final days = due.daysUntil(now);
      return days <= 0 ? '今天已逾期' : '逾期 $days 天';
    }
    final day = Formatters.relativeDay(due, now: now);
    return switch (this) {
      HomeworkTask(hasDueTime: true) => '$day ${Formatters.time(due)}',
      _ => day,
    };
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/tasks/domain/homework_reminder.dart';
import 'package:learning_go/features/tasks/domain/study_task.dart';
import 'package:learning_go/features/tasks/domain/task_views.dart';

void main() {
  final now = DateTime(2026, 3, 9, 14, 30);

  TodoTask todo(String id, DateTime due, {DateTime? doneAt}) =>
      TodoTask(id: id, title: id, note: '', due: due, doneAt: doneAt);

  group('舊版資料相容', () {
    test('待辦', () {
      final task = TodoTask.fromJson({
        'id': 't1',
        'title': '買筆記本',
        'desc': 'A5 方格',
        'due': '2026-03-10T14:22:31.123456',
        'doneAt': '2026-03-09T08:00:00.000',
      });
      expect(task.note, 'A5 方格');
      expect(task.isDone, isTrue);
      expect(TodoTask.fromJson(task.toJson()).toJson(), task.toJson());
    });

    test('作業的提醒選項與顏色', () {
      final task = HomeworkTask.fromJson({
        'id': 'h1',
        'title': '微積分習題',
        'content': '4.2 – 4.5',
        'due': '2026-03-12T00:00:00.000',
        'reminderType': '1 day before (9am)',
        'reminderAt': '2026-03-11T09:00:00.000',
        'color': 'ffff9800',
      });
      expect(task.reminder.rule, ReminderRule.dayBefore);
      expect(task.reminder.at, DateTime(2026, 3, 11, 9));
      expect(task.color, 0xFFFF9800);
      expect(task.hasDueTime, isFalse);
      expect(HomeworkTask.fromJson(task.toJson()).toJson(), task.toJson());
    });

    test('舊版改回 None 卻留著的 reminderAt 不會再觸發', () {
      final task = HomeworkTask.fromJson({
        'id': 'h1',
        'title': '報告',
        'due': '2026-03-12T00:00:00.000',
        'reminderType': 'None',
        'reminderAt': '2026-03-11T09:00:00.000',
      });
      expect(task.reminder.isSet, isFalse);
    });

    test('不認得的顏色字串當作沒有設定', () {
      final json = {'id': 'h', 'title': 'x', 'due': '2026-03-12T00:00:00.000'};
      expect(HomeworkTask.fromJson({...json, 'color': 'orange'}).color, isNull);
      expect(
        HomeworkTask.fromJson({...json, 'color': '#0B706B'}).color,
        0xFF0B706B,
      );
    });
  });

  group('逾期判斷', () {
    test('今天到期的待辦在當天結束前都不算逾期', () {
      final task = todo('a', DateTime(2026, 3, 9));
      expect(task.isOverdue(DateTime(2026, 3, 9, 23, 59, 59)), isFalse);
      expect(task.isOverdue(DateTime(2026, 3, 10)), isTrue);
    });

    test('有指定時間的作業以時間為準', () {
      final hw = HomeworkTask(
        id: 'h',
        title: 'h',
        note: '',
        due: DateTime(2026, 3, 9, 12),
        hasDueTime: true,
      );
      expect(hw.isOverdue(DateTime(2026, 3, 9, 11, 59)), isFalse);
      expect(hw.isOverdue(now), isTrue);
    });

    test('完成後不再逾期', () {
      final task = todo('a', DateTime(2026, 3, 1), doneAt: now);
      expect(task.isOverdue(now), isFalse);
    });
  });

  group('提醒時間換算', () {
    HomeworkReminder resolve(ReminderRule rule, {DateTime? deadline}) =>
        HomeworkReminder.resolve(
          rule,
          due: DateTime(2026, 3, 12),
          deadline: deadline ?? DateTime(2026, 3, 13),
        );

    test('各規則', () {
      expect(resolve(ReminderRule.dayBefore).at, DateTime(2026, 3, 11, 9));
      expect(resolve(ReminderRule.dueMorning).at, DateTime(2026, 3, 12, 9));
      // 沒有指定時間時以當天結束回推，不會變成前一天晚上。
      expect(
        resolve(ReminderRule.threeHoursBefore).at,
        DateTime(2026, 3, 12, 21),
      );
      expect(
        resolve(
          ReminderRule.threeHoursBefore,
          deadline: DateTime(2026, 3, 12, 17),
        ).at,
        DateTime(2026, 3, 12, 14),
      );
    });

    test('自訂但沒有選時間等同不提醒', () {
      expect(resolve(ReminderRule.custom).isSet, isFalse);
    });
  });

  group('畫面分組', () {
    test('依到期時間分組且不含空組', () {
      final groups = groupOpenTasks([
        todo('later', DateTime(2026, 4, 1)),
        todo('today', DateTime(2026, 3, 9)),
        todo('overdue', DateTime(2026, 3, 7)),
        todo('tomorrow', DateTime(2026, 3, 10)),
        todo('week', DateTime(2026, 3, 16)),
        todo('done', DateTime(2026, 3, 9), doneAt: now),
      ], now);

      expect(groups.map((k, v) => MapEntry(k, v.map((t) => t.id).toList())), {
        TaskBucket.overdue: ['overdue'],
        TaskBucket.today: ['today'],
        TaskBucket.tomorrow: ['tomorrow'],
        TaskBucket.thisWeek: ['week'],
        TaskBucket.later: ['later'],
      });
    });

    test('今日進度包含今天到期、逾期與今天補完的項目', () {
      final agenda = TodayAgenda.from([
        todo('due-open', DateTime(2026, 3, 9)),
        todo('overdue-open', DateTime(2026, 3, 5)),
        todo('due-done', DateTime(2026, 3, 9), doneAt: DateTime(2026, 3, 8)),
        todo('caught-up', DateTime(2026, 3, 5), doneAt: now),
        todo('old-done', DateTime(2026, 3, 5), doneAt: DateTime(2026, 3, 5)),
        todo('future', DateTime(2026, 3, 11)),
        HomeworkTask(
          id: 'hw',
          title: 'hw',
          note: '',
          due: DateTime(2026, 3, 12),
        ),
      ], now);

      expect(agenda.open.map((t) => t.id), ['overdue-open', 'due-open']);
      expect(agenda.done.map((t) => t.id), ['caught-up', 'due-done']);
      expect(agenda.progress, 0.5);
      expect(agenda.nextHomework.single.id, 'hw');
      expect(agenda.upcomingTodos.single.id, 'future');
    });

    test('沒有任務時進度為零而不是 NaN', () {
      expect(TodayAgenda.from(const [], now).progress, 0);
    });
  });
}

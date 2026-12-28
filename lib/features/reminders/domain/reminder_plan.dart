import '../../../core/utils/dates.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id.dart';
import '../../tasks/domain/study_task.dart';
import 'scheduled_alert.dart';

/// 每日讀書提醒的設定，[minuteOfDay] 是當天的第幾分鐘。
class DailyReminder {
  const DailyReminder({this.enabled = false, this.minuteOfDay = 20 * 60});

  final bool enabled;
  final int minuteOfDay;

  int get hour => minuteOfDay ~/ 60;
  int get minute => minuteOfDay % 60;

  DateTime nextAfter(DateTime now) {
    final today = now.dateOnly.add(Duration(minutes: minuteOfDay));
    return today.isAfter(now)
        ? today
        : now.addDays(1).add(Duration(minutes: minuteOfDay));
  }

  DailyReminder copyWith({bool? enabled, int? minuteOfDay}) => DailyReminder(
    enabled: enabled ?? this.enabled,
    minuteOfDay: minuteOfDay ?? this.minuteOfDay,
  );

  @override
  bool operator ==(Object other) =>
      other is DailyReminder &&
      other.enabled == enabled &&
      other.minuteOfDay == minuteOfDay;

  @override
  int get hashCode => Object.hash(enabled, minuteOfDay);
}

/// 由目前狀態推算「此刻應該有哪些排程」。純函式，不碰系統。
abstract final class ReminderPlan {
  static const timerAlertId = 1;
  static const dailyAlertId = 2;

  /// iOS 每個 App 最多保留 64 則待送通知，留一些額度給計時器與每日提醒。
  static const maxHomeworkAlerts = 56;

  static int homeworkAlertId(String homeworkId) {
    final id = stableNotificationId('homework:$homeworkId');
    // 避開保留給計時器與每日提醒的小數字。
    return id < 1000 ? id + 1000 : id;
  }

  static List<HomeworkTask> upcomingHomework(
    Iterable<HomeworkTask> homeworks,
    DateTime now,
  ) =>
      homeworks
          .where((h) => !h.isDone && (h.reminder.at?.isAfter(now) ?? false))
          .toList()
        ..sort((a, b) => a.reminder.at!.compareTo(b.reminder.at!));

  static Map<int, ScheduledAlert> build({
    required Iterable<HomeworkTask> homeworks,
    required DailyReminder daily,
    required DateTime now,
    DateTime? timerEndsAt,
    int? timerSeconds,
  }) {
    final alerts = <ScheduledAlert>[
      for (final h in upcomingHomework(homeworks, now).take(maxHomeworkAlerts))
        ScheduledAlert(
          id: homeworkAlertId(h.id),
          channel: AlertChannel.homework,
          title: h.title,
          body: _dueText(h),
          when: h.reminder.at!,
        ),
      if (timerEndsAt != null && timerEndsAt.isAfter(now))
        ScheduledAlert(
          id: timerAlertId,
          channel: AlertChannel.timer,
          title: '時間到',
          body: '完成 ${Formatters.duration(timerSeconds ?? 0)}的專注，休息一下吧。',
          when: timerEndsAt,
        ),
      if (daily.enabled)
        ScheduledAlert(
          id: dailyAlertId,
          channel: AlertChannel.daily,
          title: '今天的讀書時間',
          body: '看看今天的任務，挑一件開始。',
          when: daily.nextAfter(now),
          repeatsDaily: true,
        ),
    ];
    return {for (final a in alerts) a.id: a};
  }

  static String _dueText(HomeworkTask h) {
    final day =
        '${Formatters.monthDay(h.due)}（${Formatters.weekdayShort(h.due)}）';
    return h.hasDueTime ? '$day ${Formatters.time(h.due)} 截止' : '$day截止';
  }
}

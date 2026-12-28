import '../../../core/utils/dates.dart';
import '../../tasks/domain/study_task.dart';
import '../../timer/domain/study_log.dart';

enum StatsRange { week, month }

/// 統計的一個週期：一週（週一起算）或一個月。
class StatsPeriod {
  const StatsPeriod._(this.range, this.start, this.dayCount);

  factory StatsPeriod.containing(DateTime day, StatsRange range) {
    switch (range) {
      case StatsRange.week:
        return StatsPeriod._(range, day.startOfWeek, 7);
      case StatsRange.month:
        final start = day.startOfMonth;
        final days = start.daysUntil(DateTime(day.year, day.month + 1));
        return StatsPeriod._(range, start, days);
    }
  }

  final StatsRange range;
  final DateTime start;
  final int dayCount;

  DateTime get end => start.addDays(dayCount - 1);

  Iterable<DateTime> get days =>
      Iterable.generate(dayCount, (i) => start.addDays(i));

  StatsPeriod get previous => StatsPeriod.containing(start.addDays(-1), range);
  StatsPeriod get next => StatsPeriod.containing(end.addDays(1), range);

  bool contains(DateTime day) {
    final offset = start.daysUntil(day);
    return offset >= 0 && offset < dayCount;
  }

  /// 週期內已經過去（含今天）的天數；未來的日子不列入平均。
  int elapsedDays(DateTime now) =>
      (start.daysUntil(now) + 1).clamp(0, dayCount);
}

/// 一個週期的彙整結果，全部由紀錄即時算出，不另外儲存。
class StudyStats {
  StudyStats._({
    required this.period,
    required this.days,
    required this.previousComparableSeconds,
    required this.minutesByHour,
    required this.completedTasks,
    required this.elapsedDays,
  });

  factory StudyStats.of(
    StatsPeriod period, {
    required StudyLog log,
    required Iterable<StudyTask> tasks,
    required DateTime now,
  }) {
    final days = [for (final d in period.days) log.on(d)];
    final elapsed = period.elapsedDays(now);

    // 進行中的週期只和上一期的相同天數比較，否則星期一永遠顯示大幅退步。
    final previousDays = period.previous.days.take(
      elapsed == period.dayCount ? period.previous.dayCount : elapsed,
    );
    final previous = previousDays.fold(0, (sum, d) => sum + log.secondsOn(d));

    final byHour = List.filled(24, 0);
    for (final day in days) {
      for (final block in day.blocks) {
        for (var m = block.startMinute; m < block.endMinute;) {
          final hour = m ~/ 60;
          final next = ((hour + 1) * 60).clamp(0, block.endMinute);
          byHour[hour] += next - m;
          m = next;
        }
      }
    }

    return StudyStats._(
      period: period,
      days: days,
      previousComparableSeconds: previous,
      minutesByHour: byHour,
      completedTasks: tasks
          .where((t) => t.isDone && period.contains(t.doneAt!))
          .length,
      elapsedDays: elapsed,
    );
  }

  final StatsPeriod period;
  final List<StudyDay> days;
  final int previousComparableSeconds;

  /// 索引為小時（0–23），值為該時段累計分鐘。
  final List<int> minutesByHour;
  final int completedTasks;
  final int elapsedDays;

  int get totalSeconds => days.fold(0, (sum, d) => sum + d.seconds);

  int get averageSeconds => elapsedDays == 0 ? 0 : totalSeconds ~/ elapsedDays;

  int get studiedDays => days.where((d) => d.seconds > 0).length;

  bool get isEmpty => totalSeconds == 0;

  /// 與上一期相差的秒數；上一期沒有資料時無從比較。
  int? get deltaSeconds => previousComparableSeconds == 0
      ? null
      : totalSeconds - previousComparableSeconds;

  /// 累計最多的小時；沒有時段紀錄時為 null。
  int? get peakHour {
    var best = -1;
    for (var h = 0; h < 24; h++) {
      if (minutesByHour[h] > 0 &&
          (best < 0 || minutesByHour[h] > minutesByHour[best])) {
        best = h;
      }
    }
    return best < 0 ? null : best;
  }
}

/// 連續有讀書的天數。今天還沒開始時從昨天算起，不會在早上就歸零。
int studyStreak(StudyLog log, DateTime now) {
  var day = now.dateOnly;
  if (log.secondsOn(day) == 0) day = day.addDays(-1);
  var streak = 0;
  while (log.secondsOn(day) > 0) {
    streak++;
    day = day.addDays(-1);
  }
  return streak;
}

/// 長條圖縱軸：回傳上限與刻度間距（分鐘），刻度最多五格且為整齊的數字。
({int max, int step}) minuteAxis(int maxMinutes) {
  const steps = [5, 10, 15, 30, 60, 120, 180, 240, 360];
  for (final step in steps) {
    if (maxMinutes <= step * 4) {
      final ticks = (maxMinutes / step).ceil().clamp(1, 4);
      return (max: step * ticks, step: step);
    }
  }
  // 月檢視的單一時段可能累計超過一天，間距改用六小時的倍數。
  final step = (maxMinutes / 4 / 360).ceil() * 360;
  return (max: step * (maxMinutes / step).ceil(), step: step);
}

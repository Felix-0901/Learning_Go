import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/core/utils/dates.dart';
import 'package:learning_go/features/stats/domain/study_stats.dart';
import 'package:learning_go/features/tasks/domain/study_task.dart';
import 'package:learning_go/features/timer/domain/study_log.dart';

void main() {
  final now = DateTime(2026, 3, 11, 14, 30); // 星期三

  StudyLog log(Map<int, int> minutesByOffset, {List<StudyBlock>? blocks}) =>
      StudyLog([
        for (final e in minutesByOffset.entries)
          StudyDay(
            date: now.addDays(e.key),
            seconds: e.value * 60,
            blocks: blocks ?? const [],
          ),
      ]);

  StudyStats week(StudyLog log, {List<StudyTask> tasks = const []}) =>
      StudyStats.of(
        StatsPeriod.containing(now, StatsRange.week),
        log: log,
        tasks: tasks,
        now: now,
      );

  test('一週從星期一開始，共七天', () {
    final period = StatsPeriod.containing(now, StatsRange.week);
    expect(period.start, DateTime(2026, 3, 9));
    expect(period.end, DateTime(2026, 3, 15));
    expect(period.next.start, DateTime(2026, 3, 16));
  });

  test('月份長度與跨年', () {
    final jan = StatsPeriod.containing(DateTime(2026, 1, 20), StatsRange.month);
    expect(jan.dayCount, 31);
    expect(jan.previous.start, DateTime(2025, 12));
    expect(jan.next.dayCount, 28);
  });

  test('平均只除以已經過去的天數', () {
    final stats = week(log({0: 60, -1: 30, -2: 0}));
    expect(stats.totalSeconds, 90 * 60);
    expect(stats.elapsedDays, 3);
    expect(stats.averageSeconds, 30 * 60);
    expect(stats.studiedDays, 2);
  });

  test('進行中的一週只和上週同天數比較', () {
    // 上週一、二、三各 20 分，上週五 300 分不列入比較。
    final stats = week(log({0: 90, -9: 20, -8: 20, -7: 20, -5: 300}));
    expect(stats.previousComparableSeconds, 60 * 60);
    expect(stats.deltaSeconds, 30 * 60);
  });

  test('上一期沒有資料時不給出誤導的比較', () {
    expect(week(log({0: 90})).deltaSeconds, isNull);
  });

  test('時段分布依小時切分', () {
    final stats = week(
      log({0: 90}, blocks: [const StudyBlock(9 * 60 + 40, 11 * 60 + 10)]),
    );
    expect(stats.minutesByHour[9], 20);
    expect(stats.minutesByHour[10], 60);
    expect(stats.minutesByHour[11], 10);
    expect(stats.peakHour, 10);
  });

  test('到 24:00 的時段不會越界', () {
    final stats = week(
      log({0: 30}, blocks: [const StudyBlock(23 * 60 + 30, 1440)]),
    );
    expect(stats.minutesByHour[23], 30);
  });

  test('完成的任務以完成日計算', () {
    TodoTask done(DateTime at) =>
        TodoTask(id: '$at', title: '', note: '', due: at, doneAt: at);
    final stats = week(
      log({}),
      tasks: [done(now), done(DateTime(2026, 3, 8, 23)), done(now.addDays(1))],
    );
    expect(stats.completedTasks, 2);
  });

  group('連續天數', () {
    test('今天還沒開始時沿用到昨天', () {
      expect(studyStreak(log({-1: 10, -2: 10, -4: 10}), now), 2);
    });
    test('今天已有紀錄則包含今天', () {
      expect(studyStreak(log({0: 1, -1: 10}), now), 2);
    });
    test('沒有紀錄', () => expect(studyStreak(log({}), now), 0));
  });

  test('縱軸刻度為整齊的數字且最多四格', () {
    expect(minuteAxis(0), (max: 5, step: 5));
    expect(minuteAxis(18), (max: 20, step: 5));
    expect(minuteAxis(55), (max: 60, step: 15));
    expect(minuteAxis(61), (max: 90, step: 30));
    expect(minuteAxis(190), (max: 240, step: 60));
    expect(minuteAxis(1300), (max: 1440, step: 360));
    // 整個月同一時段的累計會超過 24 小時。
    expect(minuteAxis(1860), (max: 2160, step: 720));
    for (var m = 0; m <= 4000; m++) {
      final axis = minuteAxis(m);
      expect(axis.max, greaterThanOrEqualTo(m));
      expect(axis.max ~/ axis.step, lessThanOrEqualTo(4));
    }
  });
}

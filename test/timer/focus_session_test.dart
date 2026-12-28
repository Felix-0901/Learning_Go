import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/timer/domain/focus_session.dart';
import 'package:learning_go/features/timer/domain/study_log.dart';

void main() {
  final start = DateTime(2026, 3, 9, 14);
  DateTime at(int minutes) => start.add(Duration(minutes: minutes));

  group('FocusSession', () {
    test('暫停的時間不計入', () {
      final session = FocusSession.start(
        start,
        mode: TimerMode.stopwatch,
      ).closeAt(at(10)).resumeAt(at(40));
      expect(session.elapsedSeconds(at(45)), 15 * 60);
      expect(session.isRunning, isTrue);
    });

    test('倒數以目標為上限，結束時刻會扣掉暫停', () {
      final session = FocusSession.start(
        start,
        mode: TimerMode.countdown,
        targetSeconds: 25 * 60,
      ).closeAt(at(10)).resumeAt(at(20));

      expect(session.endsAt, at(35));
      expect(session.remainingSeconds(at(30)), 5 * 60);
      expect(session.isComplete(at(34)), isFalse);
      expect(session.isComplete(at(35)), isTrue);
      // 手機在背景放了三小時，仍然只算 25 分鐘。
      expect(session.elapsedSeconds(at(200)), 25 * 60);
      expect(session.closeAt(at(200)).segments.last.end, at(35));
    });

    test('時鐘被往回調也不會出現負數', () {
      final session = FocusSession.start(start, mode: TimerMode.stopwatch);
      expect(session.elapsedSeconds(at(-30)), 0);
      expect(session.closeAt(at(-30)).elapsedSeconds(at(0)), 0);
    });

    test('序列化後還原', () {
      final session = FocusSession.start(
        start,
        mode: TimerMode.countdown,
        targetSeconds: 1500,
      ).closeAt(at(5)).resumeAt(at(6));
      final restored = FocusSession.fromJson(session.toJson())!;
      expect(restored.mode, TimerMode.countdown);
      expect(restored.targetSeconds, 1500);
      expect(restored.elapsedSeconds(at(10)), session.elapsedSeconds(at(10)));
    });

    test('不完整的資料視為沒有進行中的計時', () {
      expect(FocusSession.fromJson({}), isNull);
      expect(FocusSession.fromJson({'segments': []}), isNull);
      expect(
        FocusSession.fromJson({
          'segments': [
            {'start': 'nope'},
          ],
        }),
        isNull,
      );
    });
  });

  group('舊版進行中計時', () {
    test('只帶入尚未入帳的時間', () {
      final legacy = LegacyActiveSession.fromJson({
        'startedAt': start.toIso8601String(),
        'accumulated': 600,
        'startTimeKey': '13:30',
        'lastSaved': 480,
      })!;
      // 已累積 10 分、入帳 8 分，加上目前跑的 5 分，應為 7 分。
      expect(legacy.migrate(at(5))!.elapsedSeconds(at(5)), 7 * 60);
    });

    test('四捨五入導致多入帳時從之後才開始算', () {
      final legacy = LegacyActiveSession.fromJson({
        'startedAt': start.toIso8601String(),
        'accumulated': 0,
        'lastSaved': 60,
      })!;
      expect(legacy.migrate(at(5))!.elapsedSeconds(at(5)), 4 * 60);
    });

    test('暫停中且全數入帳則不需要保留', () {
      final legacy = LegacyActiveSession.fromJson({
        'startedAt': null,
        'accumulated': 600,
        'lastSaved': 600,
      })!;
      expect(legacy.migrate(start), isNull);
    });
  });

  group('StudyLog', () {
    test('跨午夜的計時分別記到兩天', () {
      final from = DateTime(2026, 3, 9, 23, 30);
      final to = DateTime(2026, 3, 10, 0, 45);
      final session = FocusSession(
        mode: TimerMode.stopwatch,
        segments: [FocusSegment(from, to)],
      );
      final log = StudyLog(const []).addSession(session, to);

      expect(log.secondsOn(from), 30 * 60);
      expect(log.secondsOn(to), 45 * 60);
      expect(log.on(from).toJson()['sessions'], [
        {'start': '23:30', 'end': '24:00'},
      ]);
      expect(log.on(to).toJson()['sessions'], [
        {'start': '00:00', 'end': '00:45'},
      ]);
    });

    test('暫停會拆成兩段，時段不會把休息時間算進去', () {
      final session = FocusSession.start(
        start,
        mode: TimerMode.stopwatch,
      ).closeAt(at(10)).resumeAt(at(40));
      final log = StudyLog(const []).addSession(session, at(50));
      final day = log.on(start);
      expect(day.seconds, 20 * 60);
      expect(day.blocks.map((b) => b.minutes), [10, 10]);
    });

    test('不滿一分鐘計入總秒數但不佔時間軸', () {
      final session = FocusSession(
        mode: TimerMode.stopwatch,
        segments: [FocusSegment(start, start.add(const Duration(seconds: 40)))],
      );
      final day = StudyLog(const []).addSession(session, at(1)).on(start);
      expect(day.seconds, 40);
      expect(day.blocks, isEmpty);
    });

    test('讀得懂舊版每日紀錄，略過無法還原的跨日時段', () {
      final day = StudyDay.fromJson({
        'date': '2026-03-08',
        'seconds': 5400,
        'sessions': [
          {'start': '09:00', 'end': '10:00'},
          {'start': '23:50', 'end': '00:20'},
        ],
      });
      expect(day.date, DateTime(2026, 3, 8));
      expect(day.seconds, 5400);
      expect(day.blocks.single.minutes, 60);
    });
  });
}

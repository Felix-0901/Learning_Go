import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/core/storage/key_value_store.dart';
import 'package:learning_go/core/storage/json_store.dart';
import 'package:learning_go/features/timer/domain/focus_session.dart';
import 'package:learning_go/features/timer/state/timer_controller.dart';

import '../support/fakes.dart';

void main() {
  late FakeClock clock;
  late MemoryStore raw;

  setUp(() {
    clock = FakeClock(DateTime(2026, 3, 9, 14));
    raw = MemoryStore();
  });

  TimerController create() {
    final controller = TimerController(JsonStore(raw), clock: clock.call);
    addTearDown(controller.dispose);
    return controller;
  }

  test('開始、暫停、繼續、結束', () async {
    final timer = create();
    await timer.start();
    clock.advance(const Duration(minutes: 10));
    await timer.pause();
    clock.advance(const Duration(minutes: 5));
    await timer.start();
    clock.advance(const Duration(minutes: 20));

    expect(timer.elapsedSeconds, 30 * 60);
    expect(timer.todaySeconds, 30 * 60);
    expect(await timer.finish(), 30 * 60);
    expect(timer.session, isNull);
    expect(timer.todaySeconds, 30 * 60);
    expect(raw.data.containsKey('activeSession'), isFalse);
  });

  test('App 被關閉後重新開啟，計時持續', () async {
    await create().start();
    clock.advance(const Duration(minutes: 42));

    final reopened = create();
    await reopened.load();
    expect(reopened.isRunning, isTrue);
    expect(reopened.elapsedSeconds, 42 * 60);
    expect(reopened.needsReview, isFalse);
  });

  test('倒數在背景到期，回來時自動結算且不超計', () async {
    final timer = create();
    await timer.setMode(TimerMode.countdown);
    await timer.setCountdown(25 * 60);
    await timer.start();
    expect(timer.session!.endsAt, DateTime(2026, 3, 9, 14, 25));
    clock.advance(const Duration(hours: 2));

    final reopened = create();
    await reopened.load();
    expect(reopened.session, isNull);
    expect(reopened.finished, (mode: TimerMode.countdown, seconds: 1500));
    expect(reopened.todaySeconds, 1500);
  });

  test('倒數到期時由每秒檢查觸發完成', () async {
    final timer = create();
    await timer.setMode(TimerMode.countdown);
    await timer.setCountdown(60);
    await timer.start();
    clock.advance(const Duration(seconds: 59));
    timer.tick();
    expect(timer.finished, isNull);
    clock.advance(const Duration(seconds: 1));
    timer.tick();
    expect(timer.finished?.seconds, 60);
    expect(timer.isRunning, isFalse);
  });

  group('忘記關閉的計時', () {
    Future<TimerController> reopenAfter(Duration away) async {
      await create().start();
      clock.advance(away);
      final reopened = create();
      await reopened.load();
      return reopened;
    }

    test('超過六小時會要求確認，確認前不計入今日', () async {
      final timer = await reopenAfter(const Duration(hours: 9));
      expect(timer.needsReview, isTrue);
      expect(timer.todaySeconds, 0);
    });

    test('只保留指定長度', () async {
      final timer = await reopenAfter(const Duration(hours: 9));
      await timer.resolveReview(keep: const Duration(hours: 1));
      expect(timer.needsReview, isFalse);
      expect(timer.todaySeconds, 3600);
    });

    test('整段捨棄', () async {
      final timer = await reopenAfter(const Duration(hours: 9));
      await timer.discard();
      expect(timer.todaySeconds, 0);
      expect(raw.data.containsKey('activeSession'), isFalse);
    });
  });

  test('讀取舊版的設定、紀錄與進行中的計時', () async {
    raw.data.addAll({
      'cfg': jsonEncode({
        'todayGoalSeconds': 7200,
        'lastTimerMode': 'countdown',
        'lastCountdownSeconds': 1800,
      }),
      'timerDaily': jsonEncode([
        {
          'date': '2026-03-09',
          'seconds': 3600,
          'sessions': [
            {'start': '09:00', 'end': '10:00'},
          ],
        },
      ]),
      'activeSession': jsonEncode({
        'startedAt': '2026-03-09T13:50:00.000',
        'accumulated': 0,
        'startTimeKey': '13:50',
        'lastSaved': 540,
      }),
    });
    final timer = create();
    await timer.load();

    expect(timer.goalSeconds, 7200);
    expect(timer.countdownSeconds, 1800);
    // 已入帳 1 小時，加上尚未入帳的 1 分鐘。
    expect(timer.todaySeconds, 3660);
    expect(timer.goalReached, isFalse);
  });

  test('進行中不能切換模式或倒數長度', () async {
    final timer = create();
    await timer.start();
    await timer.setMode(TimerMode.countdown);
    await timer.setCountdown(60);
    expect(timer.mode, TimerMode.stopwatch);
    expect(timer.countdownSeconds, TimerController.defaultCountdownSeconds);
  });

  test('目標設為零等同取消', () async {
    final timer = create();
    await timer.setGoal(3600);
    expect(timer.goalSeconds, 3600);
    await timer.setGoal(0);
    expect(timer.goalSeconds, isNull);
    expect(timer.goalReached, isFalse);
  });
}

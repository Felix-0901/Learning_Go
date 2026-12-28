import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/reminders/domain/notification_gateway.dart';
import 'package:learning_go/features/reminders/domain/reminder_plan.dart';
import 'package:learning_go/features/reminders/domain/scheduled_alert.dart';
import 'package:learning_go/features/reminders/state/reminder_scheduler.dart';
import 'package:learning_go/features/tasks/domain/homework_reminder.dart';
import 'package:learning_go/features/tasks/domain/study_task.dart';

import '../support/fake_notification_gateway.dart';

void main() {
  final now = DateTime(2026, 3, 9, 14, 30);

  HomeworkTask homework(String id, DateTime? remindAt, {DateTime? doneAt}) =>
      HomeworkTask(
        id: id,
        title: id,
        note: '',
        due: DateTime(2026, 3, 12),
        doneAt: doneAt,
        reminder: remindAt == null
            ? const HomeworkReminder.none()
            : HomeworkReminder.custom(remindAt),
      );

  group('ReminderPlan', () {
    Map<int, ScheduledAlert> plan(
      Iterable<HomeworkTask> homeworks, {
      DailyReminder daily = const DailyReminder(),
      DateTime? timerEndsAt,
    }) => ReminderPlan.build(
      homeworks: homeworks,
      daily: daily,
      now: now,
      timerEndsAt: timerEndsAt,
      timerSeconds: 1500,
    );

    test('只排未完成且時間未到的作業', () {
      final alerts = plan([
        homework('future', DateTime(2026, 3, 11, 9)),
        homework('past', DateTime(2026, 3, 8, 9)),
        homework('done', DateTime(2026, 3, 11, 9), doneAt: now),
        homework('none', null),
      ]);
      expect(alerts.values.map((a) => a.title), ['future']);
      expect(alerts.values.single.body, '3 月 12 日（四）截止');
    });

    test('數量不超過 iOS 上限，優先保留最近的', () {
      final alerts = plan([
        for (var i = 100; i > 0; i--)
          homework('h$i', now.add(Duration(hours: i))),
      ]);
      expect(alerts, hasLength(ReminderPlan.maxHomeworkAlerts));
      expect(alerts.values.first.title, 'h1');
    });

    test('每日提醒算出下一次時間', () {
      const evening = DailyReminder(enabled: true, minuteOfDay: 20 * 60);
      const morning = DailyReminder(enabled: true, minuteOfDay: 7 * 60 + 30);
      expect(evening.nextAfter(now), DateTime(2026, 3, 9, 20));
      expect(morning.nextAfter(now), DateTime(2026, 3, 10, 7, 30));
      expect(
        plan([], daily: evening)[ReminderPlan.dailyAlertId]!.repeatsDaily,
        isTrue,
      );
    });

    test('倒數結束通知', () {
      final alert = plan(
        [],
        timerEndsAt: DateTime(2026, 3, 9, 14, 55),
      )[ReminderPlan.timerAlertId]!;
      expect(alert.when, DateTime(2026, 3, 9, 14, 55));
      expect(alert.body, contains('25 分'));
    });
  });

  group('ReminderScheduler', () {
    ScheduledAlert alert(int id, {int hour = 9}) => ScheduledAlert(
      id: id,
      channel: AlertChannel.homework,
      title: 'a$id',
      body: '',
      when: DateTime(2026, 3, 11, hour),
    );
    Map<int, ScheduledAlert> byId(List<ScheduledAlert> alerts) => {
      for (final a in alerts) a.id: a,
    };

    test('只套用差異', () async {
      final gateway = FakeNotificationGateway();
      final scheduler = ReminderScheduler(gateway, clock: () => now);
      await scheduler.start();
      await scheduler.apply(byId([alert(1), alert(2)]));
      gateway.calls.clear();

      await scheduler.apply(byId([alert(2), alert(3), alert(4, hour: 10)]));
      expect(gateway.calls, ['cancel 1', 'schedule 3', 'schedule 4']);
      expect(gateway.pending.keys, unorderedEquals([2, 3, 4]));

      gateway.calls.clear();
      await scheduler.apply(byId([alert(2), alert(3), alert(4, hour: 10)]));
      expect(gateway.calls, isEmpty);
    });

    test('已到時間的通知不會被收回', () async {
      final gateway = FakeNotificationGateway();
      var clock = now;
      final scheduler = ReminderScheduler(gateway, clock: () => clock);
      await scheduler.start();
      await scheduler.apply(byId([alert(1), alert(2, hour: 10)]));
      gateway.calls.clear();

      clock = DateTime(2026, 3, 11, 9);
      await scheduler.apply({});
      expect(gateway.calls, ['cancel 2']);
    });

    test('啟動前設定的目標會在啟動後補上，並清掉舊版殘留', () async {
      final gateway = FakeNotificationGateway();
      gateway.pending[99] = alert(99);
      final scheduler = ReminderScheduler(gateway, clock: () => now);
      await scheduler.apply(byId([alert(1)]));
      expect(gateway.pending.keys, [99]);
      await scheduler.start();
      expect(gateway.pending.keys, [1]);
    });

    test('外掛初始化失敗不影響 App，視為不支援', () async {
      final scheduler = ReminderScheduler(
        FakeNotificationGateway(failInitialize: true),
        clock: () => now,
      );
      await scheduler.start();
      await scheduler.apply(byId([alert(1)]));
      expect(scheduler.access, NotificationAccess.unsupported);
      expect(await scheduler.ensureAccess(), isFalse);
    });

    test('排程失敗後下一次更新會重試', () async {
      final gateway = FakeNotificationGateway()..failSchedule = true;
      final scheduler = ReminderScheduler(gateway, clock: () => now);
      await scheduler.start();
      await scheduler.apply(byId([alert(1)]));
      expect(gateway.pending, isEmpty);
      gateway.failSchedule = false;
      await scheduler.apply(byId([alert(1)]));
      expect(gateway.pending.keys, [1]);
    });

    test('取得授權後重送先前的排程', () async {
      final gateway = FakeNotificationGateway(
        current: NotificationAccess.denied,
      );
      final scheduler = ReminderScheduler(gateway, clock: () => now);
      await scheduler.start();
      await scheduler.apply(byId([alert(1)]));
      gateway.calls.clear();
      expect(await scheduler.ensureAccess(), isTrue);
      expect(gateway.calls, ['cancelAll', 'schedule 1']);
    });
  });
}

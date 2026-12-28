import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/features/reminders/domain/notification_gateway.dart';
import 'package:learning_go/features/reminders/domain/reminder_plan.dart';
import 'package:learning_go/features/tasks/domain/homework_reminder.dart';
import 'package:learning_go/features/tasks/domain/study_task.dart';
import 'package:material_ui/material_ui.dart';

import '../support/test_app.dart';

void main() {
  testWidgets('新增待辦後出現在今天，勾選完成並復原', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    expect(find.text('今天沒有到期的任務'), findsOneWidget);

    await tester.tap(find.text('新增任務'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '新增待辦'));
    await tester.pumpAndSettle();
    expect(find.text('請輸入標題'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '背單字');
    await tester.tap(find.widgetWithText(ChoiceChip, '今天'));
    await tester.tap(find.widgetWithText(FilledButton, '新增待辦'));
    await tester.pumpAndSettle();
    expect(find.text('背單字'), findsOneWidget);
    expect(find.text('完成 0 / 1'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('完成 1 / 1'), findsOneWidget);

    await tester.tap(find.text('復原'));
    await tester.pumpAndSettle();
    expect(find.text('完成 0 / 1'), findsOneWidget);
    expect((jsonDecode(app.store.data['todos']!) as List), hasLength(1));
  });

  testWidgets('設定提醒的作業會排程，完成後取消', (tester) async {
    final app = TestApp();
    app.notifications.current = NotificationAccess.denied;
    await app.pump(tester);

    await tester.tap(find.text('新增任務'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('作業').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '線代作業');
    await tester.ensureVisible(find.text('當天 9:00'));
    await tester.tap(find.text('當天 9:00'));
    await tester.pumpAndSettle();
    // 第一次選提醒才要求授權。
    expect(app.notifications.current, NotificationAccess.granted);

    // 之後改到期日，提醒時間跟著改。
    await tester.ensureVisible(find.text('一週後'));
    await tester.tap(find.text('一週後'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '新增作業'));
    await tester.pumpAndSettle();

    final homework = app.deps.tasks.homeworks.single;
    expect(homework.reminder.rule, ReminderRule.dueMorning);
    final id = ReminderPlan.homeworkAlertId(homework.id);
    expect(app.notifications.pending[id]!.when, DateTime(2026, 3, 16, 9));

    await app.deps.tasks.setDone(homework.id, true);
    await tester.pumpAndSettle();
    expect(app.notifications.pending, isEmpty);
  });

  testWidgets('編輯作業改回不提醒，排程隨之取消', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await app.deps.tasks.save(
      HomeworkTask(
        id: 'h1',
        title: '報告',
        note: '',
        due: DateTime(2026, 3, 12),
        reminder: HomeworkReminder.custom(DateTime(2026, 3, 11, 20)),
      ),
    );
    await tester.pumpAndSettle();
    expect(app.notifications.pending, hasLength(1));

    await tester.tap(find.text('報告'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('不提醒'));
    await tester.tap(find.text('不提醒'));
    await tester.tap(find.widgetWithText(FilledButton, '儲存'));
    await tester.pumpAndSettle();
    expect(app.notifications.pending, isEmpty);
    expect(app.deps.tasks.homeworks.single.reminder.isSet, isFalse);
  });

  testWidgets('計時收起後繼續，首頁顯示進行中', (tester) async {
    final app = TestApp();
    await app.pump(tester);
    await tester.tap(find.text('開始專注'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('倒數'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25 分'));
    await tester.tap(find.text('開始'));
    await tester.pump();
    expect(
      app.notifications.pending[ReminderPlan.timerAlertId]!.when,
      DateTime(2026, 3, 9, 14, 55),
    );

    await tester.tap(find.byTooltip('收起'));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(app.deps.timer.isRunning, isTrue);
    expect(find.text('專注中'), findsOneWidget);

    app.clock.advance(const Duration(minutes: 25));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(app.deps.timer.todaySeconds, 25 * 60);
    expect(find.text('25 分'), findsOneWidget);

    await tester.tap(find.text('開始專注'));
    await tester.pumpAndSettle();
    expect(find.text('完成 25 分專注'), findsOneWidget);
  });

  testWidgets('忘記關閉的計時由使用者決定保留多少', (tester) async {
    final app = TestApp(
      data: {
        'activeSession': jsonEncode({
          'mode': 'stopwatch',
          'segments': [
            {'start': '2026-03-09T02:00:00.000'},
          ],
        }),
      },
    );
    await app.pump(tester);
    await tester.tap(find.text('確認這段時間'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('只計前 1 小時'));
    await tester.pumpAndSettle();
    expect(app.deps.timer.todaySeconds, 3600);
    expect(find.text('開始專注'), findsOneWidget);
  });

  testWidgets('不支援的平台顯示說明而不是壞掉的按鈕', (tester) async {
    final app = TestApp();
    app.enhancement.isSupported = false;
    await app.pump(tester);
    await tester.tap(find.text('影像').last);
    await tester.pumpAndSettle();
    expect(find.text('此平台不支援影像強化'), findsOneWidget);
    expect(find.text('從相簿選擇'), findsNothing);
  });

  testWidgets('在其他分頁按返回會先回到今天', (tester) async {
    await TestApp().pump(tester);
    await tester.tap(find.text('統計'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('今日任務'), findsOneWidget);
  });
}

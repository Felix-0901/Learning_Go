import 'package:flutter/foundation.dart';

import '../core/storage/json_store.dart';
import '../core/storage/key_value_store.dart';
import '../core/utils/dates.dart';
import '../features/reminders/domain/notification_gateway.dart';
import '../features/reminders/state/reminder_coordinator.dart';
import '../features/reminders/state/reminder_scheduler.dart';
import '../features/settings/state/settings_controller.dart';
import '../features/tasks/state/tasks_controller.dart';
import '../features/timer/state/timer_controller.dart';

/// 組裝整個 App 的物件。平台相關的實作都從這裡注入，測試時可以替換。
class AppDependencies {
  AppDependencies({
    required this.store,
    required NotificationGateway notifications,
    this.clock = DateTime.now,
  }) {
    final json = JsonStore(store);
    tasks = TasksController(json, clock: clock);
    timer = TimerController(json, clock: clock);
    settings = SettingsController(json);
    reminders = ReminderScheduler(notifications, clock: clock);
    _coordinator = ReminderCoordinator(
      tasks: tasks,
      timer: timer,
      settings: settings,
      scheduler: reminders,
      clock: clock,
    );
  }

  final KeyValueStore store;
  final Clock clock;

  late final TasksController tasks;
  late final TimerController timer;
  late final SettingsController settings;
  late final ReminderScheduler reminders;
  late final ReminderCoordinator _coordinator;

  /// 讀取所有本機資料。首次與匯入備份後都會呼叫。
  Future<void> load() =>
      Future.wait([tasks.load(), timer.load(), settings.load()]);

  /// 啟動通知同步，不阻擋第一個畫面。
  Future<void> startBackgroundWork() => _coordinator.start();

  /// 從背景回到前景：補算倒數、重新確認通知授權與時區。
  Future<void> onResume() async {
    timer.tick();
    await reminders.reschedule();
  }

  @visibleForTesting
  void dispose() {
    _coordinator.dispose();
    tasks.dispose();
    timer.dispose();
    settings.dispose();
    reminders.dispose();
  }
}

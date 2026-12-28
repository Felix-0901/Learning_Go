import 'dart:async';

import '../../../core/utils/dates.dart';
import '../../settings/state/settings_controller.dart';
import '../../tasks/state/tasks_controller.dart';
import '../../timer/state/timer_controller.dart';
import '../domain/reminder_plan.dart';
import 'reminder_scheduler.dart';

/// 監聽任務、計時與設定，任何一項改變就重新推算應有的通知。
class ReminderCoordinator {
  ReminderCoordinator({
    required this._tasks,
    required this._timer,
    required this._settings,
    required this._scheduler,
    required this._clock,
  });

  final TasksController _tasks;
  final TimerController _timer;
  final SettingsController _settings;
  final ReminderScheduler _scheduler;
  final Clock _clock;

  /// 開始同步。初始化外掛需要時間，呼叫端不必等待就能顯示畫面。
  Future<void> start() async {
    for (final source in [_tasks, _timer, _settings]) {
      source.addListener(_sync);
    }
    _sync();
    await _scheduler.start();
  }

  void _sync() {
    final session = _timer.session;
    unawaited(
      _scheduler.apply(
        ReminderPlan.build(
          homeworks: _tasks.homeworks,
          daily: _settings.dailyReminder,
          now: _clock(),
          timerEndsAt: session?.endsAt,
          timerSeconds: session?.targetSeconds,
        ),
      ),
    );
  }

  void dispose() {
    for (final source in [_tasks, _timer, _settings]) {
      source.removeListener(_sync);
    }
  }
}

import 'package:flutter/foundation.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/storage/json_store.dart';
import '../../reminders/domain/reminder_plan.dart';

enum AppearanceMode { system, light, dark }

/// 使用者偏好設定。
class SettingsController extends ChangeNotifier {
  SettingsController(this._store);

  final JsonStore _store;

  AppearanceMode _appearance = AppearanceMode.system;
  DailyReminder _dailyReminder = const DailyReminder();

  AppearanceMode get appearance => _appearance;
  DailyReminder get dailyReminder => _dailyReminder;

  Future<void> load() async {
    final json = await _store.readMap(StorageKeys.settings);
    _appearance = AppearanceMode.values.firstWhere(
      (m) => m.name == json['appearance'],
      orElse: () => AppearanceMode.system,
    );
    const fallback = DailyReminder();
    final minute = asInt(json['dailyReminderMinute']);
    _dailyReminder = DailyReminder(
      enabled: json['dailyReminderEnabled'] == true,
      minuteOfDay: minute != null && minute >= 0 && minute < 1440
          ? minute
          : fallback.minuteOfDay,
    );
    notifyListeners();
  }

  Future<void> setAppearance(AppearanceMode mode) {
    _appearance = mode;
    return _commit();
  }

  Future<void> setDailyReminder(DailyReminder reminder) {
    _dailyReminder = reminder;
    return _commit();
  }

  Future<void> _commit() {
    notifyListeners();
    return _store.write(StorageKeys.settings, {
      'appearance': _appearance.name,
      'dailyReminderEnabled': _dailyReminder.enabled,
      'dailyReminderMinute': _dailyReminder.minuteOfDay,
    });
  }
}

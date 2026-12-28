import '../../../core/storage/json_store.dart';
import '../../../core/utils/dates.dart';

/// 提醒規則。[wireName] 是舊版直接存進 JSON 的英文選項文字，不能更動。
enum ReminderRule {
  none('None', '不提醒'),
  dayBefore('1 day before (9am)', '前一天早上 9:00'),
  dueMorning('Due morning (9am)', '當天早上 9:00'),
  threeHoursBefore('3 hours before', '截止前 3 小時'),
  custom('Custom', '自訂時間');

  const ReminderRule(this.wireName, this.label);

  final String wireName;
  final String label;

  static ReminderRule fromWire(Object? value) =>
      values.firstWhere((r) => r.wireName == value, orElse: () => none);
}

/// 作業提醒：規則加上換算後的實際時刻。
class HomeworkReminder {
  const HomeworkReminder.none() : rule = ReminderRule.none, at = null;

  const HomeworkReminder._(this.rule, this.at);

  const HomeworkReminder.custom(DateTime this.at) : rule = ReminderRule.custom;

  /// 依截止時刻換算。到期日改變時必須重新呼叫，否則會留下舊的提醒時間。
  factory HomeworkReminder.resolve(
    ReminderRule rule, {
    required DateTime due,
    required DateTime deadline,
    DateTime? customAt,
  }) {
    final at = switch (rule) {
      ReminderRule.none => null,
      ReminderRule.dayBefore => due.addDays(-1).add(_nineAm),
      ReminderRule.dueMorning => due.dateOnly.add(_nineAm),
      ReminderRule.threeHoursBefore => deadline.subtract(
        const Duration(hours: 3),
      ),
      ReminderRule.custom => customAt,
    };
    if (at == null) return const HomeworkReminder.none();
    return HomeworkReminder._(rule, at);
  }

  factory HomeworkReminder.fromJson(JsonMap json) {
    final at = asDateTime(json['reminderAt']);
    final rule = ReminderRule.fromWire(json['reminderType']);
    // 舊版把提醒改回「不提醒」時沒有清掉 reminderAt，以規則為準。
    if (rule == ReminderRule.none || at == null) {
      return const HomeworkReminder.none();
    }
    return HomeworkReminder._(rule, at);
  }

  static const _nineAm = Duration(hours: 9);

  final ReminderRule rule;
  final DateTime? at;

  bool get isSet => at != null;

  JsonMap toJson() => {
    'reminderType': rule.wireName,
    'reminderAt': ?at?.toIso8601String(),
  };
}

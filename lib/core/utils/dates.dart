/// 以「日」為單位的時間運算。加減天數一律走 DateTime 建構子，
/// 避免用 24 小時相加在日光節約時間切換日算錯。
extension DateOnly on DateTime {
  DateTime get dateOnly => DateTime(year, month, day);

  DateTime addDays(int days) => DateTime(year, month, day + days);

  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;

  /// 相差幾個日曆日；[other] 較晚時為正。
  int daysUntil(DateTime other) => DateTime.utc(
    other.year,
    other.month,
    other.day,
  ).difference(DateTime.utc(year, month, day)).inDays;

  /// 該週的星期一。
  DateTime get startOfWeek => addDays(1 - weekday);

  DateTime get startOfMonth => DateTime(year, month);

  /// 儲存用的日期鍵，例如 `2026-03-09`。
  String get dayKey =>
      '${year.toString().padLeft(4, '0')}-${_two(month)}-${_two(day)}';

  /// 儲存用的時間鍵，例如 `08:05`。
  String get timeKey => '${_two(hour)}:${_two(minute)}';
}

String _two(int v) => v.toString().padLeft(2, '0');

DateTime? parseDayKey(String key) {
  final parsed = DateTime.tryParse(key);
  return parsed?.dateOnly;
}

/// 可注入的時鐘，測試時以固定時間取代。
typedef Clock = DateTime Function();

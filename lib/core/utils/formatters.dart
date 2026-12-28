import 'package:intl/intl.dart';

import 'dates.dart';

/// 顯示用的中文日期與時間長度。
abstract final class Formatters {
  static const _weekdays = ['一', '二', '三', '四', '五', '六', '日'];
  static final _time = DateFormat('HH:mm');

  static String weekday(DateTime d) => '星期${_weekdays[d.weekday - 1]}';

  static String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];

  /// `12 月 28 日`
  static String monthDay(DateTime d) => '${d.month} 月 ${d.day} 日';

  /// 半年以外又跨年才需要年份，十二月看一月的日期不必加上年份。
  static String date(DateTime d, {required DateTime now}) =>
      d.year == now.year || now.daysUntil(d).abs() < 180
      ? monthDay(d)
      : '${d.year} 年 ${monthDay(d)}';

  static String time(DateTime d) => _time.format(d);

  /// 今天、明天、昨天，或一週內用星期表示，其餘用日期。
  static String relativeDay(DateTime d, {required DateTime now}) {
    final days = now.daysUntil(d);
    return switch (days) {
      0 => '今天',
      1 => '明天',
      2 => '後天',
      -1 => '昨天',
      > 2 && < 7 => '${monthDay(d)}（${weekdayShort(d)}）',
      _ => date(d, now: now),
    };
  }

  static String dateTime(DateTime d, {required DateTime now}) =>
      '${relativeDay(d, now: now)} ${time(d)}';

  /// 讀書時間：`45 分`、`2 小時`、`1 小時 5 分`。未滿一分鐘顯示秒。
  static String duration(int seconds) {
    if (seconds <= 0) return '0 分';
    if (seconds < 60) return '$seconds 秒';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h == 0) return '$m 分';
    return m == 0 ? '$h 小時' : '$h 小時 $m 分';
  }

  /// 計時顯示：一小時以內為 `mm:ss`，否則 `h:mm:ss`。
  static String clock(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600;
    final m = ((s % 3600) ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return h == 0 ? '$m:$sec' : '$h:$m:$sec';
  }

  static String fileSize(int bytes) {
    if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
    return '${(bytes / (1024 * 1024)).round()} MB';
  }
}

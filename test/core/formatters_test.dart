import 'package:flutter_test/flutter_test.dart';
import 'package:learning_go/core/utils/dates.dart';
import 'package:learning_go/core/utils/formatters.dart';
import 'package:learning_go/core/utils/id.dart';

void main() {
  final now = DateTime(2026, 3, 9, 14, 30); // 星期一

  test('讀書時間長度', () {
    expect(Formatters.duration(0), '0 分');
    expect(Formatters.duration(42), '42 秒');
    expect(Formatters.duration(45 * 60), '45 分');
    expect(Formatters.duration(7200), '2 小時');
    expect(Formatters.duration(3900), '1 小時 5 分');
  });

  test('計時器讀數', () {
    expect(Formatters.clock(-3), '00:00');
    expect(Formatters.clock(65), '01:05');
    expect(Formatters.clock(3661), '1:01:01');
  });

  test('相對日期', () {
    String rel(int days) => Formatters.relativeDay(now.addDays(days), now: now);
    expect(rel(0), '今天');
    expect(rel(1), '明天');
    expect(rel(2), '後天');
    expect(rel(-1), '昨天');
    expect(rel(4), '3 月 13 日（五）');
    expect(rel(30), '4 月 8 日');
    expect(rel(-90), '12 月 9 日');
    expect(rel(-300), '2025 年 5 月 13 日');
  });

  test('日期運算以日曆日為準', () {
    expect(DateTime(2026, 3, 9, 23, 59).daysUntil(DateTime(2026, 3, 10)), 1);
    expect(DateTime(2026, 1, 31).addDays(1), DateTime(2026, 2));
    expect(DateTime(2026, 3, 15).startOfWeek, DateTime(2026, 3, 9));
    expect(DateTime(2026, 3, 9).dayKey, '2026-03-09');
  });

  test('通知 ID 對相同字串固定，且落在 31 位元內', () {
    expect(stableNotificationId('homework:abc'), 0x55e01355);
    expect(
      stableNotificationId('homework:abc'),
      isNot(stableNotificationId('homework:abd')),
    );
    expect(stableNotificationId('任意內容'), inInclusiveRange(0, 0x7fffffff));
  });
}

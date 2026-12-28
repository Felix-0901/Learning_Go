import 'dart:convert';
import 'dart:math';

import '../core/constants/storage_keys.dart';
import '../core/storage/key_value_store.dart';
import '../core/utils/dates.dart';

/// 是否以示範資料執行：`--dart-define=DEMO_DATA=true`。
///
/// 只寫在記憶體裡，不會碰到使用者的儲存；正式建置沒有這個參數，
/// 相關程式碼會在編譯時移除。
const useDemoData = bool.fromEnvironment('DEMO_DATA');

/// 產生以 [now] 為基準、每次都相同的示範資料。
MemoryStore demoStore(DateTime now) {
  final today = now.dateOnly;
  String due(int days, [int hour = 0, int minute = 0]) => today
      .addDays(days)
      .add(Duration(hours: hour, minutes: minute))
      .toIso8601String();
  String doneAt(int days, int hour) => due(days, hour);

  final todos = [
    {'id': 't1', 'title': '背多益單字第 12 回', 'desc': '', 'due': due(0)},
    {
      'id': 't2',
      'title': '整理統計學第三章筆記',
      'desc': '抽樣分配與中央極限定理',
      'due': due(0),
      'doneAt': doneAt(0, 8),
    },
    {'id': 't3', 'title': '歸還圖書館的書', 'desc': '', 'due': due(1)},
    {'id': 't4', 'title': '預習作業系統：排程', 'desc': '', 'due': due(3)},
    {'id': 't5', 'title': '影印期末考古題', 'desc': '', 'due': due(5)},
    {'id': 't6', 'title': '回覆專題組員時間調查', 'desc': '', 'due': due(9)},
    {
      'id': 't7',
      'title': '選課加簽單',
      'desc': '',
      'due': due(-2),
      'doneAt': doneAt(-2, 15),
    },
  ];
  final homeworks = [
    {
      'id': 'h1',
      'title': '資料結構作業三：紅黑樹',
      'content': '實作插入與刪除，附上複雜度分析',
      'due': due(0, 23, 59),
      'hasDueTime': true,
      'reminderType': '3 hours before',
      'reminderAt': due(0, 20, 59),
      'color': 'ff3b7dd8',
    },
    {
      'id': 'h2',
      'title': '管理資訊系統個案報告',
      'content': '',
      'due': due(2, 12),
      'hasDueTime': true,
      'reminderType': '1 day before (9am)',
      'reminderAt': due(1, 9),
      'color': 'ffd9822b',
    },
    {
      'id': 'h3',
      'title': '線性代數習題 5.1 – 5.3',
      'content': '',
      'due': due(4),
      'reminderType': 'Due morning (9am)',
      'reminderAt': due(4, 9),
      'color': 'ff8566c9',
    },
    {
      'id': 'h4',
      'title': '資料庫正規化練習',
      'content': '',
      'due': due(8),
      'reminderType': 'None',
      'color': 'ff3f9d63',
    },
    {
      'id': 'h5',
      'title': '英文寫作初稿',
      'content': '',
      'due': due(-1),
      'reminderType': 'None',
      'doneAt': doneAt(-1, 21),
    },
  ];

  final random = Random(7);
  final days = <Map<String, Object>>[];
  for (var offset = -45; offset <= 0; offset++) {
    // 偶爾休息一天，讓圖表有自然的起伏。
    if (offset < 0 && offset % 6 == 0) continue;
    final blocks = <Map<String, String>>[];
    var minutes = 0;
    final starts = offset == 0
        ? const [9 * 60 + 10]
        : [9 * 60 + 10, 14 * 60, 20 * 60 + 15];
    for (final start in starts) {
      if (offset != 0 && random.nextInt(5) == 0) continue;
      final length = offset == 0 ? 80 : 30 + random.nextInt(65);
      minutes += length;
      blocks.add({'start': _hhmm(start), 'end': _hhmm(start + length)});
    }
    if (minutes == 0) continue;
    days.add({
      'date': today.addDays(offset).dayKey,
      'seconds': minutes * 60,
      'sessions': blocks,
    });
  }

  final notes = [
    {
      'id': 'v1',
      'name': '統計學 第三章 抽樣分配',
      'path': 'demo-1.m4a',
      'createdAt': due(0, 10, 12),
      'durationMs': const Duration(minutes: 48, seconds: 20).inMilliseconds,
      'transcript':
          '今天要講的是抽樣分配，也就是樣本統計量本身的分配。\n'
          '假設母體的平均數是 μ、標準差是 σ，每次抽 n 個樣本算出平均數，'
          '把這些平均數畫成直方圖，就會得到樣本平均數的抽樣分配。\n'
          '這個分配的平均數等於母體平均數，標準差則是 σ 除以根號 n，我們稱它為標準誤。\n'
          '當 n 夠大的時候，不管母體是什麼形狀，抽樣分配都會接近常態，這就是中央極限定理。\n'
          '期中考會考標準誤的計算，記得把課本第 142 頁的例題做過一次。',
    },
    {
      'id': 'v2',
      'name': '專題討論：資料庫設計',
      'path': 'demo-2.m4a',
      'createdAt': due(-1, 16, 5),
      'durationMs': const Duration(minutes: 22, seconds: 41).inMilliseconds,
      'transcript': '訂單和商品是多對多，中間需要一張明細表，單價要存在明細裡，之後調價才不會影響舊訂單。',
    },
    {
      'id': 'v3',
      'name': '錄音 ${today.addDays(-3).month}/${today.addDays(-3).day} 13:20',
      'path': 'demo-3.m4a',
      'createdAt': due(-3, 13, 20),
      'durationMs': const Duration(minutes: 6, seconds: 3).inMilliseconds,
    },
  ];

  return MemoryStore({
    StorageKeys.voiceNotes: jsonEncode(notes),
    StorageKeys.todos: jsonEncode(todos),
    StorageKeys.homeworks: jsonEncode(homeworks),
    StorageKeys.studyDays: jsonEncode(days),
    StorageKeys.timerConfig: jsonEncode({
      'todayGoalSeconds': 3 * 3600,
      'lastTimerMode': 'countdown',
      'lastCountdownSeconds': 25 * 60,
    }),
    StorageKeys.settings: jsonEncode({
      'appearance': 'system',
      'dailyReminderEnabled': true,
      'dailyReminderMinute': 20 * 60,
    }),
  });
}

String _hhmm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

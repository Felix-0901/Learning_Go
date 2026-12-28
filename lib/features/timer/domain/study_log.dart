import 'dart:collection';

import '../../../core/storage/json_store.dart';
import '../../../core/utils/dates.dart';
import 'focus_session.dart';

/// 一天之內的一段讀書時間，以當天第幾分鐘表示；跨到午夜時結束為 1440。
class StudyBlock {
  const StudyBlock(this.startMinute, this.endMinute);

  static StudyBlock? fromJson(JsonMap json) {
    final start = _parse(json['start']);
    final end = _parse(json['end']);
    // 舊版跨午夜的紀錄結束早於開始，無法還原是哪一天，略過不畫。
    if (start == null || end == null || end <= start) return null;
    return StudyBlock(start, end);
  }

  final int startMinute;
  final int endMinute;

  int get minutes => endMinute - startMinute;

  JsonMap toJson() => {
    'start': _format(startMinute),
    'end': _format(endMinute),
  };

  static int? _parse(Object? raw) {
    if (raw is! String) return null;
    final parts = raw.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 24 || m < 0 || m > 59) {
      return null;
    }
    final total = h * 60 + m;
    return total <= 1440 ? total : null;
  }

  static String _format(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';
}

class StudyDay {
  const StudyDay({
    required this.date,
    this.seconds = 0,
    this.blocks = const [],
  });

  factory StudyDay.fromJson(JsonMap json) => StudyDay(
    date: parseDayKey(json['date'] as String)!,
    seconds: asInt(json['seconds']) ?? 0,
    blocks: [
      for (final raw in (json['sessions'] as List?) ?? const [])
        if (raw is Map) ?StudyBlock.fromJson(raw.cast<String, dynamic>()),
    ],
  );

  final DateTime date;
  final int seconds;
  final List<StudyBlock> blocks;

  StudyDay add(int moreSeconds, StudyBlock? block) => StudyDay(
    date: date,
    seconds: seconds + moreSeconds,
    blocks: [...blocks, ?block],
  );

  JsonMap toJson() => {
    'date': date.dayKey,
    'seconds': seconds,
    if (blocks.isNotEmpty) 'sessions': [for (final b in blocks) b.toJson()],
  };
}

/// 某一天分到的時間。
typedef DaySlice = ({DateTime day, int seconds, StudyBlock? block});

/// 把一段時間依午夜切開，每一天各自入帳。
Iterable<DaySlice> sliceByDay(DateTime start, DateTime end) sync* {
  var cursor = start;
  while (cursor.isBefore(end)) {
    final midnight = cursor.addDays(1);
    final sliceEnd = end.isBefore(midnight) ? end : midnight;
    final seconds = sliceEnd.difference(cursor).inSeconds;
    if (seconds > 0) {
      final from = cursor.hour * 60 + cursor.minute;
      final to = sliceEnd == midnight
          ? 1440
          : sliceEnd.hour * 60 + sliceEnd.minute;
      yield (
        day: cursor.dateOnly,
        seconds: seconds,
        // 不滿一分鐘的片段計入總時間，但在時間軸上沒有寬度，不另外記錄。
        block: to > from ? StudyBlock(from, to) : null,
      );
    }
    cursor = sliceEnd;
  }
}

/// 不可變的讀書紀錄，以日期為鍵。
class StudyLog {
  StudyLog._(this._days);

  factory StudyLog(Iterable<StudyDay> days) {
    final map = SplayTreeMap<String, StudyDay>();
    for (final day in days) {
      map[day.date.dayKey] = day;
    }
    return StudyLog._(map);
  }

  final SplayTreeMap<String, StudyDay> _days;

  Iterable<StudyDay> get days => _days.values;

  StudyDay on(DateTime date) =>
      _days[date.dayKey] ?? StudyDay(date: date.dateOnly);

  int secondsOn(DateTime date) => _days[date.dayKey]?.seconds ?? 0;

  /// 加入一次計時的所有片段；[now] 用來截止仍在進行的片段。
  StudyLog addSession(FocusSession session, DateTime now) {
    final next = SplayTreeMap<String, StudyDay>.of(_days);
    for (final segment in session.closeAt(now).segments) {
      for (final slice in sliceByDay(segment.start, segment.end!)) {
        final key = slice.day.dayKey;
        final day = next[key] ?? StudyDay(date: slice.day);
        next[key] = day.add(slice.seconds, slice.block);
      }
    }
    return StudyLog._(next);
  }

  List<JsonMap> toJson() => [for (final d in days) d.toJson()];
}

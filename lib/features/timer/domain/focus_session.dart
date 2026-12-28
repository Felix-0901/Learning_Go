import '../../../core/storage/json_store.dart';

/// 名稱會寫進儲存資料，不能更動。
enum TimerMode { stopwatch, countdown }

/// 一段連續的專注時間；[end] 為 null 表示仍在計時。
class FocusSegment {
  const FocusSegment(this.start, [this.end]);

  final DateTime start;
  final DateTime? end;

  int seconds(DateTime now) {
    final s = (end ?? now).difference(start).inSeconds;
    return s < 0 ? 0 : s;
  }
}

/// 進行中的計時。
///
/// 只記錄每次開始與暫停的時刻，經過的秒數永遠由時鐘推算，
/// 所以 App 進入背景、被系統回收或裝置重新開機都不影響結果。
class FocusSession {
  const FocusSession({
    required this.mode,
    required this.segments,
    this.targetSeconds,
  });

  factory FocusSession.start(
    DateTime now, {
    required TimerMode mode,
    int? targetSeconds,
  }) => FocusSession(
    mode: mode,
    targetSeconds: mode == TimerMode.countdown ? targetSeconds : null,
    segments: [FocusSegment(now)],
  );

  final TimerMode mode;

  /// 倒數的目標秒數，碼錶模式為 null。
  final int? targetSeconds;
  final List<FocusSegment> segments;

  bool get isRunning => segments.isNotEmpty && segments.last.end == null;

  DateTime get startedAt => segments.first.start;

  int get _closedSeconds => segments
      .where((s) => s.end != null)
      .fold(0, (sum, s) => sum + s.seconds(s.end!));

  /// 倒數預定結束的時刻；暫停中或碼錶模式為 null。
  DateTime? get endsAt {
    final target = targetSeconds;
    if (target == null || !isRunning) return null;
    return segments.last.start.add(Duration(seconds: target - _closedSeconds));
  }

  int elapsedSeconds(DateTime now) {
    final total = segments.fold(0, (sum, s) => sum + s.seconds(now));
    final target = targetSeconds;
    return target != null && total > target ? target : total;
  }

  int remainingSeconds(DateTime now) =>
      (targetSeconds ?? 0) - elapsedSeconds(now);

  bool isComplete(DateTime now) =>
      targetSeconds != null && elapsedSeconds(now) >= targetSeconds!;

  /// 目前這一段已經連續跑了多久，用來偵測「忘記關」的計時。
  Duration runningFor(DateTime now) =>
      isRunning ? now.difference(segments.last.start) : Duration.zero;

  /// 結束目前這一段。倒數已超時的話，以預定結束時刻為準。
  FocusSession closeAt(DateTime now) {
    if (!isRunning) return this;
    final last = segments.last;
    final limit = endsAt;
    var end = limit != null && now.isAfter(limit) ? limit : now;
    if (end.isBefore(last.start)) end = last.start;
    return _withSegments([
      ...segments.take(segments.length - 1),
      FocusSegment(last.start, end),
    ]);
  }

  FocusSession resumeAt(DateTime now) =>
      isRunning ? this : _withSegments([...segments, FocusSegment(now)]);

  FocusSession _withSegments(List<FocusSegment> next) =>
      FocusSession(mode: mode, targetSeconds: targetSeconds, segments: next);

  JsonMap toJson() => {
    'mode': mode.name,
    'targetSeconds': ?targetSeconds,
    'segments': [
      for (final s in segments)
        {'start': s.start.toIso8601String(), 'end': ?s.end?.toIso8601String()},
    ],
  };

  static FocusSession? fromJson(JsonMap json) {
    final raw = json['segments'];
    if (raw is! List) return null;
    final segments = <FocusSegment>[];
    for (final entry in raw) {
      if (entry is! Map) return null;
      final start = asDateTime(entry['start']);
      if (start == null) return null;
      segments.add(FocusSegment(start, asDateTime(entry['end'])));
    }
    if (segments.isEmpty) return null;
    final target = asInt(json['targetSeconds']);
    return FocusSession(
      mode: json['mode'] == TimerMode.countdown.name && target != null
          ? TimerMode.countdown
          : TimerMode.stopwatch,
      targetSeconds: target,
      segments: segments,
    );
  }
}

/// 舊版 `activeSession` 的格式。
///
/// 舊版每分鐘把部分秒數寫進當日紀錄，並以 `lastSaved` 標記已入帳的量，
/// 因此只能帶入尚未入帳的部分，否則會重複計算。
class LegacyActiveSession {
  const LegacyActiveSession({
    required this.accumulatedSeconds,
    required this.savedSeconds,
    this.startedAt,
  });

  static LegacyActiveSession? fromJson(JsonMap json) {
    if (!json.containsKey('accumulated')) return null;
    return LegacyActiveSession(
      startedAt: asDateTime(json['startedAt']),
      accumulatedSeconds: asInt(json['accumulated']) ?? 0,
      savedSeconds: asInt(json['lastSaved']) ?? 0,
    );
  }

  final DateTime? startedAt;
  final int accumulatedSeconds;
  final int savedSeconds;

  /// 尚未入帳的時間換成一段；沒有需要帶入的時間則為 null。
  FocusSession? migrate(DateTime now) {
    final pending = Duration(seconds: accumulatedSeconds - savedSeconds);
    final started = startedAt;
    if (started != null) {
      final start = started.subtract(pending);
      return FocusSession(
        mode: TimerMode.stopwatch,
        segments: [FocusSegment(start.isAfter(now) ? now : start)],
      );
    }
    if (pending <= Duration.zero) return null;
    return FocusSession(
      mode: TimerMode.stopwatch,
      segments: [FocusSegment(now.subtract(pending), now)],
    );
  }
}

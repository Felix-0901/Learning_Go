import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/constants/storage_keys.dart';
import '../../../core/storage/json_store.dart';
import '../../../core/utils/dates.dart';
import '../domain/focus_session.dart';
import '../domain/study_log.dart';

/// 剛結束的一次計時，供完成畫面顯示。
typedef FinishedSession = ({TimerMode mode, int seconds});

/// 讀書計時與每日紀錄。
///
/// 狀態改變（開始、暫停、結束）才通知一般監聽者；每秒的走動另外由 [ticks] 發出，
/// 只有正在顯示時間的元件需要監聽。
class TimerController extends ChangeNotifier {
  TimerController(this._store, {this._clock = DateTime.now});

  /// 連續計時超過這個長度，下次開啟時會詢問是否忘記關閉。
  static const staleAfter = Duration(hours: 6);
  static const defaultCountdownSeconds = 25 * 60;

  final JsonStore _store;
  final Clock _clock;
  final _Ticks _ticks = _Ticks();
  Timer? _ticker;

  StudyLog _log = StudyLog(const []);
  FocusSession? _session;
  FinishedSession? _finished;
  bool _needsReview = false;

  int? _goalSeconds;
  TimerMode _mode = TimerMode.stopwatch;
  int _countdownSeconds = defaultCountdownSeconds;

  Listenable get ticks => _ticks;
  StudyLog get log => _log;
  FocusSession? get session => _session;
  bool get isRunning => _session?.isRunning ?? false;

  /// 倒數自然結束後的結果，直到使用者按掉或開始下一次。
  FinishedSession? get finished => _finished;

  /// 開啟 App 時發現計時跑了異常久，等待使用者決定保留多少。
  bool get needsReview => _needsReview;

  int? get goalSeconds => _goalSeconds;
  TimerMode get mode => _session?.mode ?? _mode;
  int get countdownSeconds => _countdownSeconds;

  int get elapsedSeconds => _session?.elapsedSeconds(_clock()) ?? 0;

  /// 畫面上的主要讀數：碼錶為已過時間，倒數為剩餘時間。
  int get displaySeconds {
    final current = _session;
    if (current == null) {
      return mode == TimerMode.countdown ? countdownSeconds : 0;
    }
    return current.mode == TimerMode.countdown
        ? current.remainingSeconds(_clock())
        : elapsedSeconds;
  }

  /// 含進行中計時的今日秒數。
  int get todaySeconds => _includingSession.secondsOn(_clock());

  /// 含進行中計時的紀錄，統計頁使用。
  StudyLog get _includingSession {
    final current = _session;
    return current == null || _needsReview
        ? _log
        : _log.addSession(current, _clock());
  }

  StudyLog get liveLog => _includingSession;

  bool get goalReached => _goalSeconds != null && todaySeconds >= _goalSeconds!;

  Future<void> load() async {
    _log = StudyLog(
      await _store.readList(StorageKeys.studyDays, StudyDay.fromJson),
    );

    final config = await _store.readMap(StorageKeys.timerConfig);
    _goalSeconds = asInt(config['todayGoalSeconds']);
    _mode = config['lastTimerMode'] == TimerMode.countdown.name
        ? TimerMode.countdown
        : TimerMode.stopwatch;
    _countdownSeconds =
        asInt(config['lastCountdownSeconds']) ?? defaultCountdownSeconds;

    await _restoreSession();
    notifyListeners();
  }

  Future<void> _restoreSession() async {
    final json = await _store.readMap(StorageKeys.activeSession);
    if (json.isEmpty) return;
    final now = _clock();
    final legacy = LegacyActiveSession.fromJson(json);
    _session = legacy != null
        ? legacy.migrate(now)
        : FocusSession.fromJson(json);
    await _saveSession();

    final current = _session;
    if (current == null || !current.isRunning) return;
    if (current.isComplete(now)) {
      await _complete(current);
    } else if (current.targetSeconds == null &&
        current.runningFor(now) > staleAfter) {
      _needsReview = true;
    } else {
      _startTicker();
    }
  }

  Future<void> setGoal(int? seconds) async {
    _goalSeconds = seconds == null || seconds <= 0 ? null : seconds;
    notifyListeners();
    await _saveConfig();
  }

  Future<void> setMode(TimerMode mode) async {
    if (_session != null || _mode == mode) return;
    _mode = mode;
    _finished = null;
    notifyListeners();
    await _saveConfig();
  }

  Future<void> setCountdown(int seconds) async {
    if (_session != null || seconds <= 0) return;
    _countdownSeconds = seconds;
    _finished = null;
    notifyListeners();
    await _saveConfig();
  }

  /// 開始新的計時，或從暫停繼續。
  Future<void> start() async {
    if (isRunning) return;
    final now = _clock();
    _finished = null;
    _session =
        _session?.resumeAt(now) ??
        FocusSession.start(now, mode: _mode, targetSeconds: _countdownSeconds);
    _startTicker();
    notifyListeners();
    await _saveSession();
  }

  Future<void> pause() async {
    final current = _session;
    if (current == null || !current.isRunning) return;
    _stopTicker();
    _session = current.closeAt(_clock());
    notifyListeners();
    await _saveSession();
  }

  /// 結束並記入每日紀錄，回傳本次秒數。
  Future<int> finish() async {
    final current = _session;
    if (current == null) return 0;
    final now = _clock();
    final seconds = current.elapsedSeconds(now);
    await _record(current, now);
    return seconds;
  }

  /// 放棄本次計時，不留紀錄。
  Future<void> discard() async {
    _stopTicker();
    _session = null;
    _needsReview = false;
    notifyListeners();
    await _saveSession();
  }

  /// 處理忘記關閉的計時：只保留從開始起算的 [keep]，其餘捨棄。
  Future<void> resolveReview({required Duration keep}) async {
    final current = _session;
    if (current == null || !_needsReview) return;
    await _record(current, current.segments.last.start.add(keep));
  }

  void dismissFinished() {
    if (_finished == null) return;
    _finished = null;
    notifyListeners();
  }

  Future<void> _complete(FocusSession current) async {
    final now = _clock();
    _finished = (mode: current.mode, seconds: current.elapsedSeconds(now));
    await _record(current, now);
  }

  Future<void> _record(FocusSession current, DateTime now) async {
    _stopTicker();
    _log = _log.addSession(current, now);
    _session = null;
    _needsReview = false;
    notifyListeners();
    // 先寫紀錄再清掉進行中的計時：萬一在兩次寫入之間被關閉，時間不會遺失。
    await _store.write(StorageKeys.studyDays, _log.toJson());
    await _saveSession();
  }

  Future<void> _saveSession() async {
    final current = _session;
    if (current == null) {
      await _store.remove(StorageKeys.activeSession);
    } else {
      await _store.write(StorageKeys.activeSession, current.toJson());
    }
  }

  Future<void> _saveConfig() => _store.write(StorageKeys.timerConfig, {
    'todayGoalSeconds': _goalSeconds,
    'lastTimerMode': _mode.name,
    'lastCountdownSeconds': _countdownSeconds,
  });

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
  }

  /// 每秒檢查倒數是否到期。App 從背景回來時也會主動呼叫，不必等下一秒。
  void tick() {
    final current = _session;
    if (current != null && current.isRunning && current.isComplete(_clock())) {
      unawaited(_complete(current));
    }
    _ticks.emit();
  }

  @override
  void dispose() {
    _stopTicker();
    _ticks.dispose();
    super.dispose();
  }
}

class _Ticks extends ChangeNotifier {
  void emit() => notifyListeners();
}

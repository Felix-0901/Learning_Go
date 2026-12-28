import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/utils/dates.dart';
import '../domain/notification_gateway.dart';
import '../domain/scheduled_alert.dart';

/// 讓系統排程與 App 狀態保持一致。
///
/// 呼叫端只描述「應該有哪些排程」，由這裡比對差異後新增、更新或取消。
/// 比起在每個操作裡各自呼叫排程與取消，不會有漏掉的路徑
/// （例如作業完成後仍然跳出提醒）。
class ReminderScheduler extends ChangeNotifier {
  ReminderScheduler(this._gateway, {this._clock = DateTime.now});

  final NotificationGateway _gateway;
  final Clock _clock;

  Map<int, ScheduledAlert> _applied = {};
  Map<int, ScheduledAlert> _desired = {};
  bool _running = false;
  bool _started = false;

  NotificationAccess _access = NotificationAccess.unsupported;
  NotificationAccess get access => _access;

  bool _punctual = true;

  /// 為 false 時，計時結束的通知可能被系統延後。
  bool get punctual => _punctual;

  /// 初始化失敗不應該擋住 App 啟動，因此只記錄錯誤。
  Future<void> start() async {
    try {
      await _gateway.initialize();
      _access = await _gateway.access();
      _punctual = await _gateway.isPunctual();
      await _gateway.cancelAllPending();
      _started = true;
    } catch (e, s) {
      debugPrint('ReminderScheduler: 初始化失敗：$e\n$s');
      _access = NotificationAccess.unsupported;
    }
    notifyListeners();
    await _drain();
  }

  /// 更新目標狀態；同一時間只會有一個套用流程，期間的更新會合併。
  Future<void> apply(Map<int, ScheduledAlert> desired) {
    _desired = desired;
    return _drain();
  }

  /// 使用者開啟提醒時呼叫，回傳是否可以送出通知。
  Future<bool> ensureAccess() async {
    if (_access == NotificationAccess.unsupported) return false;
    if (_access != NotificationAccess.granted) {
      _access = await _gateway.requestAccess();
      notifyListeners();
      // 先前因為沒有權限而被系統拒絕的排程要重送。
      if (_access == NotificationAccess.granted) await reschedule();
    }
    return _access == NotificationAccess.granted;
  }

  Future<void> requestPunctual() async {
    await _gateway.requestPunctual();
    await reschedule();
  }

  /// 回到前景時重新確認授權，並在時區可能改變後重排全部。
  Future<void> reschedule() async {
    if (!_started) return;
    try {
      await _gateway.initialize();
      final access = await _gateway.access();
      final punctual = await _gateway.isPunctual();
      if (access != _access || punctual != _punctual) {
        _access = access;
        _punctual = punctual;
        notifyListeners();
      }
      await _gateway.cancelAllPending();
      _applied = {};
    } catch (e) {
      debugPrint('ReminderScheduler: 重新排程失敗：$e');
    }
    await _drain();
  }

  Future<void> _drain() async {
    if (!_started || _running) return;
    _running = true;
    try {
      while (!mapEquals(_applied, _desired)) {
        final target = _desired;
        for (final alert in _applied.values.toList()) {
          if (target.containsKey(alert.id)) continue;
          // 時間已到的通知不取消：倒數在背景到期時，App 結算與系統送出幾乎同時發生，
          // 取消會把使用者正要收到的那一則收回。
          final alreadyDue =
              !alert.repeatsDaily && !alert.when.isAfter(_clock());
          if (!alreadyDue) await _gateway.cancel(alert.id);
        }
        for (final alert in target.values) {
          if (_applied[alert.id] != alert) await _gateway.schedule(alert);
        }
        _applied = target;
      }
    } catch (e) {
      // 保留 _applied 不動，下一次狀態變動會再嘗試。
      debugPrint('ReminderScheduler: 套用排程失敗：$e');
    } finally {
      _running = false;
    }
  }
}

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/notification_gateway.dart';
import '../domain/scheduled_alert.dart';

/// 讓系統排程與 App 狀態保持一致。
///
/// 呼叫端只描述「應該有哪些排程」，由這裡比對差異後新增、更新或取消。
/// 比起在每個操作裡各自呼叫排程與取消，不會有漏掉的路徑
/// （例如作業完成後仍然跳出提醒）。
class ReminderScheduler extends ChangeNotifier {
  ReminderScheduler(this._gateway);

  final NotificationGateway _gateway;

  Map<int, ScheduledAlert> _applied = {};
  Map<int, ScheduledAlert> _desired = {};
  bool _running = false;
  bool _started = false;

  NotificationAccess _access = NotificationAccess.unsupported;
  NotificationAccess get access => _access;

  /// 初始化失敗不應該擋住 App 啟動，因此只記錄錯誤。
  Future<void> start() async {
    try {
      await _gateway.initialize();
      _access = await _gateway.access();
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

  /// 回到前景時重新確認授權，並在時區可能改變後重排全部。
  Future<void> reschedule() async {
    if (!_started) return;
    try {
      await _gateway.initialize();
      final access = await _gateway.access();
      if (access != _access) {
        _access = access;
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
        for (final id in _applied.keys.toList()) {
          if (!target.containsKey(id)) await _gateway.cancel(id);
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

import 'scheduled_alert.dart';

enum NotificationAccess {
  /// 此平台沒有排程通知（網頁、Linux、Windows）。
  unsupported,
  denied,
  granted,
}

/// 系統通知的邊界。平台差異與外掛都藏在實作後面。
abstract interface class NotificationGateway {
  /// 初始化外掛與時區；不會跳出授權視窗。
  Future<void> initialize();

  Future<NotificationAccess> access();

  /// 要求授權，回傳結果。只在使用者主動開啟提醒時呼叫。
  Future<NotificationAccess> requestAccess();

  Future<void> schedule(ScheduledAlert alert);
  Future<void> cancel(int id);

  /// 清掉所有尚未送出的排程，包含舊版 App 留下的。
  Future<void> cancelAllPending();
}

class UnsupportedNotificationGateway implements NotificationGateway {
  const UnsupportedNotificationGateway();

  @override
  Future<void> initialize() async {}

  @override
  Future<NotificationAccess> access() async => NotificationAccess.unsupported;

  @override
  Future<NotificationAccess> requestAccess() async =>
      NotificationAccess.unsupported;

  @override
  Future<void> schedule(ScheduledAlert alert) async {}

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAllPending() async {}
}

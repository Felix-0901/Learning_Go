import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/notification_gateway.dart';
import '../domain/scheduled_alert.dart';

/// 依平台選擇實作。只有手機與 macOS 具備排程通知。
NotificationGateway createNotificationGateway() {
  if (kIsWeb) return const UnsupportedNotificationGateway();
  return switch (defaultTargetPlatform) {
    TargetPlatform.android ||
    TargetPlatform.iOS ||
    TargetPlatform.macOS => LocalNotificationGateway(),
    _ => const UnsupportedNotificationGateway(),
  };
}

/// 以 flutter_local_notifications 實作。
class LocalNotificationGateway implements NotificationGateway {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _pluginReady = false;
  bool _exactAlarms = false;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
  MacOSFlutterLocalNotificationsPlugin? get _macos => _plugin
      .resolvePlatformSpecificImplementation<
        MacOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize() async {
    if (!_pluginReady) {
      tzdata.initializeTimeZones();
      // 授權延後到使用者第一次設定提醒時才要求，不在啟動時打斷。
      const darwin = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: darwin,
          macOS: darwin,
        ),
      );
      _pluginReady = true;
    }
    // timezone 套件的 local 預設是 UTC，不設定的話每日提醒會差八小時。
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      debugPrint('LocalNotificationGateway: 無法取得時區，沿用 ${tz.local}：$e');
    }
    _exactAlarms = await _android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<NotificationAccess> access() async {
    final enabled = switch (defaultTargetPlatform) {
      TargetPlatform.android => await _android?.areNotificationsEnabled(),
      TargetPlatform.iOS => (await _ios?.checkPermissions())?.isEnabled,
      TargetPlatform.macOS => (await _macos?.checkPermissions())?.isEnabled,
      _ => null,
    };
    return _toAccess(enabled);
  }

  @override
  Future<NotificationAccess> requestAccess() async {
    final granted = switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        await _android?.requestNotificationsPermission(),
      TargetPlatform.iOS => await _ios?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      ),
      TargetPlatform.macOS => await _macos?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      ),
      _ => null,
    };
    return _toAccess(granted);
  }

  @override
  Future<bool> isPunctual() async => _android == null || _exactAlarms;

  @override
  Future<void> requestPunctual() async {
    _exactAlarms = await _android?.requestExactAlarmsPermission() ?? false;
  }

  @override
  Future<void> schedule(ScheduledAlert alert) => _plugin.zonedSchedule(
    id: alert.id,
    title: alert.title,
    body: alert.body,
    scheduledDate: tz.TZDateTime.from(alert.when, tz.local),
    notificationDetails: _details(alert.channel),
    androidScheduleMode: _exactAlarms && alert.channel == AlertChannel.timer
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: alert.repeatsDaily
        ? DateTimeComponents.time
        : null,
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAllPending() => _plugin.cancelAllPendingNotifications();

  static NotificationAccess _toAccess(bool? enabled) =>
      enabled ?? false ? NotificationAccess.granted : NotificationAccess.denied;

  static NotificationDetails _details(AlertChannel channel) {
    final (id, name, description) = switch (channel) {
      AlertChannel.homework => ('homework', '作業提醒', '在你設定的時間提醒作業截止'),
      AlertChannel.timer => ('timer', '計時結束', '倒數計時結束時通知'),
      AlertChannel.daily => ('daily', '每日讀書提醒', '每天固定時間提醒開始讀書'),
    };
    const darwin = DarwinNotificationDetails(
      presentAlert: true,
      presentSound: true,
    );
    return NotificationDetails(
      android: AndroidNotificationDetails(
        id,
        name,
        channelDescription: description,
        importance: Importance.high,
        priority: Priority.high,
        category: channel == AlertChannel.timer
            ? AndroidNotificationCategory.alarm
            : AndroidNotificationCategory.reminder,
      ),
      iOS: darwin,
      macOS: darwin,
    );
  }
}

import 'package:learning_go/features/reminders/domain/notification_gateway.dart';
import 'package:learning_go/features/reminders/domain/scheduled_alert.dart';

class FakeNotificationGateway implements NotificationGateway {
  FakeNotificationGateway({
    this.current = NotificationAccess.granted,
    this.failInitialize = false,
  });

  NotificationAccess current;
  NotificationAccess onRequest = NotificationAccess.granted;
  bool failInitialize;
  bool failSchedule = false;

  final Map<int, ScheduledAlert> pending = {};
  final List<String> calls = [];

  @override
  Future<void> initialize() async {
    if (failInitialize) throw StateError('plugin missing');
  }

  @override
  Future<NotificationAccess> access() async => current;

  @override
  Future<NotificationAccess> requestAccess() async => current = onRequest;

  bool punctual = true;

  @override
  Future<bool> isPunctual() async => punctual;

  @override
  Future<void> requestPunctual() async => punctual = true;

  @override
  Future<void> schedule(ScheduledAlert alert) async {
    if (failSchedule) throw StateError('schedule failed');
    calls.add('schedule ${alert.id}');
    pending[alert.id] = alert;
  }

  @override
  Future<void> cancel(int id) async {
    calls.add('cancel $id');
    pending.remove(id);
  }

  @override
  Future<void> cancelAllPending() async {
    calls.add('cancelAll');
    pending.clear();
  }
}

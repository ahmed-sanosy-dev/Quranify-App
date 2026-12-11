import 'notification_gateway.dart';

/// تنفيذ بلا إشعارات: المنصات التي لا تدعم الإشعارات المحلية (الويب).
class NoopNotificationGateway implements NotificationGateway {
  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => false;

  @override
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async {}

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}
  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

NotificationGateway createPlatformNotificationGateway() =>
    NoopNotificationGateway();

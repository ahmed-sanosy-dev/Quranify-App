// ربط تذكير الورد بالإشعار المحلي (FR-31) عبر بوابة وهمية.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGateway implements NotificationGateway {
  bool permission = true;
  int initializeCalls = 0;
  int cancelAllCalls = 0;
  final List<int> cancelledIds = <int>[];
  List<List<int>> scheduled = <List<int>>[];

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<bool> requestPermission() async => permission;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    scheduled.add(<int>[hour, minute]);
  }

  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async =>
      scheduled.add(<int>[hour, minute]);

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}
  @override
  Future<void> cancel(int id) async => cancelledIds.add(id);

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('التفعيل يطلب الإذن ثم يجدول على ٨ مساءً', () async {
    final gateway = _FakeGateway();
    final settings = ReminderSettings();
    final scheduler = ReminderScheduler(settings: settings, gateway: gateway);

    expect(await scheduler.enable(), isTrue);
    expect(settings.enabled, isTrue);
    expect(gateway.scheduled, <List<int>>[
      <int>[20, 0]
    ]);
  });

  test('رفض الإذن يترك التذكير مقفولًا ولا يجدول', () async {
    final gateway = _FakeGateway()..permission = false;
    final settings = ReminderSettings();
    final scheduler = ReminderScheduler(settings: settings, gateway: gateway);

    expect(await scheduler.enable(), isFalse);
    expect(settings.enabled, isFalse);
    expect(gateway.scheduled, isEmpty);
  });

  test('أثناء الإنصات يُلغى التذكير ولا يُجدول', () async {
    final gateway = _FakeGateway();
    final settings = ReminderSettings();
    await settings.setEnabled(true);
    final scheduler = ReminderScheduler(settings: settings, gateway: gateway);

    await scheduler.sync(isListening: true);
    expect(gateway.scheduled, isEmpty);
    expect(gateway.cancelledIds, <int>[kReminderNotificationId],
        reason: 'أثناء الإنصات بيلغي تذكيره هو، مش كل الإشعارات');
    expect(gateway.cancelAllCalls, 0,
        reason: 'cancelAll بيمسح الأذان وتذكيرات المناسبات');

    await scheduler.sync();
    expect(gateway.scheduled.length, 1);
  });

  test('تغيير الوقت يعيد الجدولة بالوقت الجديد', () async {
    final gateway = _FakeGateway();
    final settings = ReminderSettings();
    await settings.setEnabled(true);
    final scheduler = ReminderScheduler(settings: settings, gateway: gateway);

    await scheduler.setTime(hour: 6, minute: 30);
    expect(gateway.scheduled.last, <int>[6, 30]);
  });

  test('الإيقاف يلغي المجدول', () async {
    final gateway = _FakeGateway();
    final settings = ReminderSettings();
    final scheduler = ReminderScheduler(settings: settings, gateway: gateway);

    await settings.setEnabled(true);
    await scheduler.disable();
    expect(settings.enabled, isFalse);
    expect(gateway.cancelledIds, <int>[kReminderNotificationId]);
    expect(gateway.cancelAllCalls, 0);
  });
}

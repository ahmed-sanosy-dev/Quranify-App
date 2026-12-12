// (٤) تذكير الورد اليومي: كان الكود موجود ومحدش بينده عليه، وكان بيلغي كل
// الإشعارات لما يتوقف — وده بيمسح الأذان وتذكيرات المناسبات معاه.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_boot.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingGateway implements NotificationGateway {
  final List<(int, int)> daily = <(int, int)>[];
  final List<int> cancelled = <int>[];
  int cancelAllCalls = 0;
  bool permission = true;

  @override
  Future<void> initialize() async {}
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
  }) async =>
      daily.add((hour, minute));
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
  Future<void> cancel(int id) async => cancelled.add(id);
  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الورد مفعّل ⇒ جدولة يومية بالوقت المحفوظ', () async {
    final settings = ReminderSettings();
    await settings.setTime(hour: 21, minute: 15);
    await settings.setEnabled(true);
    final gateway = _RecordingGateway();

    await ReminderScheduler(settings: settings, gateway: gateway).sync();

    expect(gateway.daily, <(int, int)>[(21, 15)]);
  });

  test('الورد مقفول ⇒ يلغي تذكيره بس، مش كل الإشعارات', () async {
    final settings = ReminderSettings();
    await settings.setEnabled(false);
    final gateway = _RecordingGateway();

    await ReminderScheduler(settings: settings, gateway: gateway).sync();

    expect(gateway.daily, isEmpty);
    expect(gateway.cancelled, <int>[kReminderNotificationId],
        reason: 'الإلغاء لازم يكون بمعرّف التذكير نفسه');
    expect(gateway.cancelAllCalls, 0,
        reason: 'cancelAll بيمسح الأذان وتذكيرات المناسبات معاه');
  });

  test('إيقاف التذكير من الإعدادات بيلغي تذكيره بس', () async {
    final settings = ReminderSettings();
    await settings.setEnabled(true);
    final gateway = _RecordingGateway();
    final scheduler = ReminderScheduler(settings: settings, gateway: gateway);

    await scheduler.disable();

    expect(settings.enabled, isFalse);
    expect(gateway.cancelled, <int>[kReminderNotificationId]);
    expect(gateway.cancelAllCalls, 0);
  });

  test('بدء التطبيق بيعيد جدولة التذكير لو مفعّل', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reminderHour': 6,
      'reminderMinute': 30,
      'reminderEnabled': true,
    });
    final settings = ReminderSettings();
    final gateway = _RecordingGateway();

    await resyncWirdReminderOnStartup(
      scheduler: ReminderScheduler(settings: settings, gateway: gateway),
    );

    expect(gateway.daily, <(int, int)>[(6, 30)]);
  });

  test('بدء التطبيق والتذكير مقفول ⇒ مفيش جدولة ومفيش مسح لكل الإشعارات',
      () async {
    final settings = ReminderSettings();
    final gateway = _RecordingGateway();

    await resyncWirdReminderOnStartup(
      scheduler: ReminderScheduler(settings: settings, gateway: gateway),
    );

    expect(gateway.daily, isEmpty);
    expect(gateway.cancelAllCalls, 0);
  });
}

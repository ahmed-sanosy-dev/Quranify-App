// جدولة الأذان: سطح واحد لكل نوع صوت.
//
// الأذان المسجّل ⇒ منبّه أصلي بس (الخدمة هي اللي بتشغّل الصوت وبتعرض الإشعار).
// النغمة القصيرة ⇒ إشعار مجدول بس.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGateway implements NotificationGateway {
  final List<int> scheduled = <int>[];
  final List<int> cancelled = <int>[];
  final List<String?> sounds = <String?>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {
    scheduled.add(id);
    sounds.add(soundResource);
  }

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
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> calls;

  setUp(() {
    calls = <MethodCall>[];
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(AdhanAlarms.channelName),
      (call) async {
        calls.add(call);
        return call.method == 'canScheduleExact' ? true : true;
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel(AdhanAlarms.channelName), null);
  });

  test('صوت أذان مسجّل: منبّه أصلي لكل صلاة مفعّلة، ومفيش إشعار مجدول',
      () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    await settings.setSound(PrayerSound.makkah);

    final gateway = _FakeGateway();
    final scheduler = AdhanScheduler(
        settings: settings, gateway: gateway, alarms: AdhanAlarms());
    final count = await scheduler.sync(now: DateTime(2026, 12, 15, 1));

    expect(count, greaterThan(0));
    final native = calls.where((c) => c.method == 'schedule').toList();
    expect(native.length, count, reason: 'منبّه أصلي لكل تنبيه مجدول');
    final args = native.first.arguments as Map<Object?, Object?>;
    expect(args['resource'], 'adhan_makkah');
    expect(args['atMillis'], isA<int>());
    // مفيش إشعار مجدول: الخدمة هي اللي بتعرض كارت الأذان (بأزراره وسطر
    // وقته). لو جدولنا إشعار كمان، المستخدم بيشوف إشعارين ويسمع صوتين.
    expect(gateway.scheduled, isEmpty,
        reason: 'الأذان المسجّل سطحه واحد: منبّه أصلي + كارت الخدمة');
  });

  test('نغمة قصيرة: مفيش منبّه أصلي، الإشعار بس', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    await settings.setSound(PrayerSound.chime);

    final gateway = _FakeGateway();
    final scheduler = AdhanScheduler(
        settings: settings, gateway: gateway, alarms: AdhanAlarms());
    final count = await scheduler.sync(now: DateTime(2026, 12, 15, 1));

    expect(count, greaterThan(0));
    expect(calls.where((c) => c.method == 'schedule'), isEmpty);
    expect(gateway.scheduled.length, count);
  });

  test('الصلاة المقفولة: بيتلغى المنبّه الأصلي والإشعار', () async {
    final settings = PrayerSettings();
    await settings.load();
    final gateway = _FakeGateway();
    final scheduler = AdhanScheduler(
        settings: settings, gateway: gateway, alarms: AdhanAlarms());

    await scheduler.sync(now: DateTime(2026, 12, 15, 1));

    expect(gateway.scheduled, isEmpty);
    expect(calls.where((c) => c.method == 'cancel').length, greaterThan(0));
  });
}

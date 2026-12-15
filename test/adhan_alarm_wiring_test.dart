// المنبّه الأصلي لازم يتجدول فعلًا — مش بس الكود يكون موجود.
//
// عيب (١٥ ديسمبر ٢٠٢٦، مقاس على المحاكي): `AdhanScheduler` كان بيتعمل من غير
// `alarms`، فكل نداء `alarms?.schedule(...)` كان no-op. الاختبارات القديمة
// كانت بتقرا كود Kotlin وبتنجح، والخدمة عمرها ما اشتغلت على الجهاز. الاختبار
// ده بيسأل: الـscheduler اللي التطبيق بيستخدمه فعلًا عنده منبّهات؟
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _FakeGateway implements NotificationGateway {
  final List<int> scheduled = <int>[];
  final List<int> cancelled = <int>[];

  @override
  Future<void> initialize() async {}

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
  Future<void> cancelAll() async {}

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async =>
      scheduled.add(id);

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {}

  @override
  Future<bool> requestPermission() async => true;
}

class _FakeAlarms extends AdhanAlarms {
  final List<int> scheduled = <int>[];
  final List<int> cancelled = <int>[];

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String rawResource,
  }) async {
    scheduled.add(id);
    return true;
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // `setupServiceLocator` بيهاجر تنزيلات قديمة في الخلفية، وده بينده
    // path_provider اللي مش موجود في اختبار Dart.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => Directory.systemTemp.path,
    );
  });

  test('الـscheduler اللي التطبيق بيستخدمه عنده منبّهات أصلية', () async {
    await setupServiceLocator(audioHandler: FakeAudioHandler());
    final scheduler = getIt<AdhanScheduler>();
    expect(scheduler.alarms, isNotNull,
        reason: 'من غير AdhanAlarms مفيش منبّه أصلي، فخدمة الأذان ما بتشتغلش');
  });

  test('صوت أذان مسجّل ⇒ منبّه أصلي، ومفيش إشعار مجدول (سطح واحد)', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setSound(PrayerSound.makkah);
    for (final name in PrayerName.values) {
      await settings.setEnabled(name, true);
    }
    final gateway = _FakeGateway();
    final alarms = _FakeAlarms();
    final scheduler =
        AdhanScheduler(settings: settings, gateway: gateway, alarms: alarms);

    final count = await scheduler.sync(now: DateTime.now());

    expect(count, greaterThan(0));
    expect(alarms.scheduled, isNotEmpty,
        reason: 'الأذان المسجّل لازم يجدول منبّه أصلي');
    expect(gateway.scheduled, isEmpty,
        reason: 'مفيش إشعار مجدول للأذان المسجّل: الخدمة هي اللي بتعرضه');
  });

  test('نغمة قصيرة ⇒ إشعار مجدول ومفيش منبّه أصلي', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setSound(PrayerSound.soft);
    for (final name in PrayerName.values) {
      await settings.setEnabled(name, true);
    }
    final gateway = _FakeGateway();
    final alarms = _FakeAlarms();
    final scheduler =
        AdhanScheduler(settings: settings, gateway: gateway, alarms: alarms);

    await scheduler.sync(now: DateTime.now());

    expect(alarms.scheduled, isEmpty);
    expect(gateway.scheduled, isNotEmpty);
  });
}

// الأذان (م٢): جدولة تنبيه الصلوات المفعّلة بالصوت المختار، وإلغاء غير المفعّل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_adhan_alarms.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeGateway implements NotificationGateway {
  final List<Map<String, Object?>> scheduled = <Map<String, Object?>>[];
  final List<int> cancelled = <int>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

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
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {
    scheduled.add(<String, Object?>{
      'id': id,
      'at': at.toIso8601String(),
      'title': title,
      'sound': soundResource,
    });
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async {}
}

/// بوابة بتحاكي مخزن قنوات أندرويد، وبتنفّذ نفس خطة الإنتاج
/// (`adhanChannelPlanFor`) عشان القناة الواحدة تتقاس فعلًا.
class _ChannelGateway extends _FakeGateway
    implements NotificationChannelCreator {
  final Map<String, String?> channels = <String, String?>{};
  final List<String> calls = <String>[];

  @override
  Future<void> ensureAdhanChannel(String? soundResource) async {
    final plan = adhanChannelPlanFor(
      soundResource: soundResource,
      existingChannelIds: channels.keys.toList(),
      knownChannelIds: kKnownAdhanChannelIds,
    );
    await applyAdhanChannelPlan(
      plan: plan,
      soundResource: soundResource,
      deleteChannel: (channelId) async {
        channels.remove(channelId);
        calls.add('delete:$channelId');
      },
      createChannel: (channelId, resource) async {
        channels.putIfAbsent(channelId, () => resource);
        calls.add('create:$resource');
      },
    );
  }
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  // الوقت بيُشتق من فجر اليوم نفسه، فالاختبار ما يعتمدش على منطقة الجهاز.
  DateTime nowBeforeFajr(PrayerSettings settings) => PrayerCalculator.timesFor(
        city: settings.city,
        date: DateTime(2026, 12, 10),
        method: settings.method,
        madhab: settings.madhab,
      )[PrayerName.fajr]!
          .subtract(const Duration(hours: 1));

  test('الجدولة بتعمل تنبيه للصلاة المفعّلة بس، بالصوت المختار', () async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    await settings.setEnabled(PrayerName.fajr, true);
    await settings.setSound(PrayerSound.chime);
    final gateway = _FakeGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    final count = await scheduler.sync(now: now);
    expect(count, AdhanScheduler.daysAhead);
    expect(gateway.scheduled.length, AdhanScheduler.daysAhead);
    expect(gateway.scheduled.first['title'], 'أذان الفجر');
    expect(gateway.scheduled.first['sound'], 'tone_chime');
    // غير المفعّل بيتلغي بمعرّفه حتى ما يفضلش من جدولة قديمة.
    expect(gateway.cancelled, isNotEmpty);
  });

  test('لو كل الصلوات مقفولة مفيش تنبيهات', () async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    final gateway = _FakeGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);
    expect(await scheduler.sync(now: now), 0);
    expect(gateway.scheduled, isEmpty);
  });

  // أندرويد بيعمل قناة الإشعار وقت عرض أول إشعار مش وقت الجدولة، فالمستخدم
  // اللي بيفعّل الأذان ما بيلاقيش قناته في إعدادات النظام يظبط صوتها منها.
  test('قناة الأذان بتتعمل أول ما يبقى فيه صلاة مفعّلة', () async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    await settings.setEnabled(PrayerName.fajr, true);
    await settings.setSound(PrayerSound.chime);
    final gateway = _ChannelGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    await scheduler.sync(now: now);

    expect(
        gateway.channels, <String, String?>{'adhan_tone_chime': 'tone_chime'},
        reason: 'قناة واحدة، معرّفها بيحمل الصوت المختار');
    // أول فتح على تثبيت نضيف: قايمة النظام فاضية، فبيمسح المعرّفات المعروفة
    // (مسح قناة مش موجودة مالوش أثر) وبعدها ينشئ قناة الصوت.
    expect(gateway.calls.last, 'create:tone_chime');
  });

  test('قناة واحدة للأذان: تغيير الصوت مرتين بيسيب قناة واحدة بصوت آخر صوت',
      () async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    await settings.setEnabled(PrayerName.fajr, true);
    final gateway = _ChannelGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    await settings.setSound(PrayerSound.soft);
    await scheduler.sync(now: now);
    await settings.setSound(PrayerSound.chime);
    await scheduler.sync(now: now);
    await settings.setSound(PrayerSound.alert);
    await scheduler.sync(now: now);

    expect(gateway.channels.length, 1,
        reason: 'قناة واحدة بس في إعدادات أندرويد');
    expect(
        gateway.channels, <String, String?>{'adhan_tone_alert': 'tone_alert'});
  });

  test('نفس الصوت ما بيعملش أي حاجة للقناة', () async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    await settings.setEnabled(PrayerName.fajr, true);
    await settings.setSound(PrayerSound.soft);
    final gateway = _ChannelGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    await scheduler.sync(now: now);
    gateway.calls.clear();
    await scheduler.sync(now: now);

    expect(gateway.calls, isEmpty,
        reason: 'إعادة الجدولة ما ترجّعش إعدادات المستخدم للقناة للافتراضي');
  });

  test('مفيش صلاة مفعّلة = مفيش قناة بتتعمل', () async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    final gateway = _ChannelGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    await scheduler.sync(now: now);

    expect(gateway.channels, isEmpty);
    expect(gateway.calls, isEmpty);
  });

  testWidgets('الشاشة بتعرض المواقيت الخمسة والمدينة والصوت', (tester) async {
    final settings = PrayerSettings();
    await settings.load();
    final now = nowBeforeFajr(settings);
    final gateway = _FakeGateway();
    final alarms = FakeAdhanAlarms();
    final scheduler =
        AdhanScheduler(settings: settings, gateway: gateway, alarms: alarms);
    await tester.pumpWidget(MaterialApp(
      theme: buildTarteelTheme(
          palette: TarteelTokens.dark, brightness: Brightness.dark),
      home: PrayerTimesPage(settings: settings, scheduler: scheduler, now: now),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    for (final name in PrayerName.values) {
      expect(find.text(name.arabic), findsWidgets);
    }
    expect(find.text('مواقيت الصلاة'), findsWidgets);
    expect(find.textContaining('الصلاة الجاية'), findsOneWidget);
    expect(find.textContaining('رشيد'), findsWidgets);

    // تفعيل الفجر من الشاشة بيجدول تنبيهه.
    await tester.tap(find.byType(Switch).first);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    // ١٥ ديسمبر ٢٠٢٦: الأذان المسجّل بقى منبّه أصلي بس، فالإشعار المجدول
    // مكانه المنبّه.
    expect(alarms.scheduled, isNotEmpty);
    expect(gateway.scheduled, isEmpty);
  });
}

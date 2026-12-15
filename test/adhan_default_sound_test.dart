// الافتراضي صوت أذان حقيقي، مش نغمة.
//
// العيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي على test10): تثبيت نضيف + تفعيل أذان
// الفجر من غير اختيار صوت ⇒ قناة `adhan` بتتعمل بـ`tone_soft`. السبب:
// `PrayerSettings.sound` كان بيبدأ `soft` و`PrayerSound.fallback` كان `soft`،
// فاللي بيفعّل الأذان بيسمع نغمة تذكير ويقول الأذان مش شغال.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_adhan_alarms.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// بوابة بتحاكي مخزن قنوات أندرويد وبتنفّذ نفس خطة الإنتاج.
class _ChannelGateway
    implements NotificationGateway, NotificationChannelCreator {
  _ChannelGateway({String? legacyChannelSound}) {
    if (legacyChannelSound != null) {
      channels[kLegacyAdhanChannelId] = legacyChannelSound;
    }
  }

  /// القنوات الموجودة على الجهاز: معرّف ⇒ اسم الصوت.
  final Map<String, String?> channels = <String, String?>{};
  final List<String> calls = <String>[];
  final List<String?> scheduledSounds = <String?>[];

  /// صوت القناة الوحيدة الظاهرة (أو null لو مفيش).
  String? get channelSound => channels.isEmpty ? null : channels.values.first;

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
  }) async =>
      scheduledSounds.add(soundResource);
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
}

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  final beforeFajr = DateTime(2026, 12, 17, 4);

  test('تثبيت نضيف: تفعيل الأذان من غير اختيار صوت بيعمل القناة بأذان مكة',
      () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    final gateway = _ChannelGateway();
    final alarms = FakeAdhanAlarms();

    await AdhanScheduler(
      settings: settings,
      gateway: gateway,
      alarms: alarms,
    ).sync(now: beforeFajr);

    expect(settings.sound, PrayerSound.makkah,
        reason: 'القيمة الابتدائية لازم تكون أذان مكة');
    expect(gateway.channelSound, PrayerSound.makkah.resource,
        reason: 'المستخدم فعّل الأذان من غير ما يختار: لازم يسمع أذان مش نغمة');
    // ١٥ ديسمبر ٢٠٢٦: الأذان المسجّل بيتشغّل من المنبّه الأصلي، فالصوت
    // بيتحدد في المنبّه نفسه، ومفيش إشعار مجدول جنبه.
    expect(alarms.scheduledResources.toSet(),
        <String>{PrayerSound.makkah.resource},
        reason: 'المنبّه الأصلي لازم يحمل صوت أذان مكة');
    expect(gateway.scheduledSounds, isEmpty,
        reason: 'إشعار مجدول جنب المنبّه = إشعارين وصوتين');
  });

  test('قناة قديمة بالنغمة ومفيش صوت محفوظ ⇒ بتتعاد بأذان مكة', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    // دي حالة كل اللي ثبّت test10: القناة اتعملت بـtone_soft.
    final gateway =
        _ChannelGateway(legacyChannelSound: PrayerSound.soft.resource);

    await AdhanScheduler(
      settings: settings,
      gateway: gateway,
      alarms: FakeAdhanAlarms(),
    ).sync(now: beforeFajr);

    expect(gateway.channelSound, PrayerSound.makkah.resource);
    expect(
        gateway.calls,
        <String>[
          'delete:adhan',
          'create:${PrayerSound.makkah.resource}',
        ],
        reason: 'الترقية لازم تصلّح القناة القديمة لوحدها');
  });

  test('اللي اختار صوت بنفسه ما يتغيّرش', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.chime.name,
    });
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    final gateway = _ChannelGateway()
      ..channels[adhanChannelIdFor(PrayerSound.chime.resource)] =
          PrayerSound.chime.resource;

    await AdhanScheduler(
      settings: settings,
      gateway: gateway,
      alarms: FakeAdhanAlarms(),
    ).sync(now: beforeFajr);

    expect(gateway.channelSound, PrayerSound.chime.resource);
    expect(gateway.calls, isEmpty, reason: 'اختيار المستخدم ما يتمسحش');
  });
}

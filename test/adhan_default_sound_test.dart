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
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// بوابة بتحاكي مخزن قنوات أندرويد وبتنفّذ نفس خطة الإنتاج.
class _ChannelGateway
    implements NotificationGateway, NotificationChannelCreator {
  _ChannelGateway({this.channelSound});

  String? channelSound;
  final List<String> calls = <String>[];
  final List<String?> scheduledSounds = <String?>[];

  @override
  Future<void> ensureAdhanChannel(String? soundResource) async {
    for (final step in adhanChannelPlan(
        existingSound: channelSound, desiredSound: soundResource)) {
      switch (step) {
        case AdhanChannelStep.delete:
          channelSound = null;
          calls.add('delete');
        case AdhanChannelStep.create:
          channelSound = soundResource;
          calls.add('create:$soundResource');
      }
    }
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

    await AdhanScheduler(settings: settings, gateway: gateway)
        .sync(now: beforeFajr);

    expect(settings.sound, PrayerSound.makkah,
        reason: 'القيمة الابتدائية لازم تكون أذان مكة');
    expect(gateway.channelSound, PrayerSound.makkah.resource,
        reason: 'المستخدم فعّل الأذان من غير ما يختار: لازم يسمع أذان مش نغمة');
    expect(gateway.scheduledSounds.toSet(), <String?>{
      PrayerSound.makkah.resource,
    }, reason: 'الإشعارات نفسها كمان لازم تتحمل بصوت أذان مكة');
  });

  test('قناة قديمة بالنغمة ومفيش صوت محفوظ ⇒ بتتعاد بأذان مكة', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    // دي حالة كل اللي ثبّت test10: القناة اتعملت بـtone_soft.
    final gateway = _ChannelGateway(channelSound: PrayerSound.soft.resource);

    await AdhanScheduler(settings: settings, gateway: gateway)
        .sync(now: beforeFajr);

    expect(gateway.channelSound, PrayerSound.makkah.resource);
    expect(gateway.calls, <String>[
      'delete',
      'create:${PrayerSound.makkah.resource}',
    ], reason: 'الترقية لازم تصلّح القناة القديمة لوحدها');
  });

  test('اللي اختار صوت بنفسه ما يتغيّرش', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.chime.name,
    });
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    final gateway = _ChannelGateway(channelSound: PrayerSound.chime.resource);

    await AdhanScheduler(settings: settings, gateway: gateway)
        .sync(now: beforeFajr);

    expect(gateway.channelSound, PrayerSound.chime.resource);
    expect(gateway.calls, isEmpty, reason: 'اختيار المستخدم ما يتمسحش');
  });
}

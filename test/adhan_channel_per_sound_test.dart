// قناة أذان واحدة لكل صوت، ومعرّفها بيحمل الصوت.
//
// العيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي على test10): قناة واحدة بمعرّف `adhan`
// كان صوتها بيتغيّر بمسحها وإعادة إنشائها بنفس المعرّف. أندرويد بيحتفظ
// بإعدادات القناة، فالصوت فضل `tone_soft` بعد اختيار «أذان مكة»: الإشعار
// بيطلع والنغمة (١٫٢٥ ثانية) هي اللي بترن مش الأذان.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_adhan_alarms.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// بوابة بتحاكي مخزن قنوات أندرويد: معرّف ⇒ الصوت اللي القناة اتعملت بيه.
///
/// كل قناة بتتعمل مرة واحدة بصوتها ومش بتتعدّل بعد كده — نفس قيد أندرويد.
class _AndroidChannels
    implements NotificationGateway, NotificationChannelCreator {
  final Map<String, String?> channels = <String, String?>{};
  final List<String> created = <String>[];
  final List<String> deleted = <String>[];
  final List<(String, String?)> scheduled = <(String, String?)>[];

  /// أندرويد ١٤ رجّع قايمة فاضية من `getNotificationChannels` (القياس اللي
  /// كشف العيب)، فبنقدر نحاكي الحالتين.
  bool listingWorks = true;

  @override
  Future<void> ensureAdhanChannel(String? soundResource) async {
    final plan = adhanChannelPlanFor(
      soundResource: soundResource,
      existingChannelIds:
          listingWorks ? channels.keys.toList() : const <String>[],
      knownChannelIds: kKnownAdhanChannelIds,
    );
    await applyAdhanChannelPlan(
      plan: plan,
      soundResource: soundResource,
      deleteChannel: (channelId) async {
        channels.remove(channelId);
        deleted.add(channelId);
      },
      createChannel: (channelId, resource) async {
        // زي أندرويد: الإنشاء لقناة موجودة مش بيغيّر صوتها.
        channels.putIfAbsent(channelId, () => resource);
        created.add(channelId);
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
      scheduled.add((adhanChannelIdFor(soundResource), soundResource));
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

  /// يشغّل التطبيق مرة: يقرا الإعدادات ويعيد جدولة الأذان.
  Future<_AndroidChannels> openApp({_AndroidChannels? existing}) async {
    final gateway = existing ?? _AndroidChannels();
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    await AdhanScheduler(
      settings: settings,
      gateway: gateway,
      alarms: FakeAdhanAlarms(),
    ).sync(now: beforeFajr);
    return gateway;
  }

  test('كل صوت أذان بيتعمل على قناته بمعرّف فيه اسم الصوت', () async {
    for (final sound in PrayerSound.values.where((s) => s.adhan)) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        PrayerSettings.soundKey: sound.name,
      });
      final gateway = await openApp();

      expect(gateway.channels.keys, <String>[adhanChannelIdFor(sound.resource)],
          reason: '${sound.name}: قناة واحدة، معرّفها بيحمل الصوت');
      expect(gateway.channels.values, <String?>[sound.resource],
          reason: '${sound.name}: القناة اتعملت بصوت تاني');
      // ١٥ ديسمبر ٢٠٢٦: الأذان المسجّل بقى منبّه أصلي بس (الخدمة هي اللي
      // بتعرض الكارت)، فمفيش إشعار مجدول على القناة. القناة لسه بتتعمل عشان
      // المستخدم يظبط صوتها من إعدادات أندرويد لو حب.
      expect(gateway.scheduled, isEmpty,
          reason: '${sound.name}: إشعار مجدول جنب المنبّه = إشعارين وصوتين');
    }
  });

  test('أربع قنوات مختلفة لأربع أصوات أذان — مفيش معرّف مشترك', () async {
    final ids = <String>{};
    for (final sound in PrayerSound.values.where((s) => s.adhan)) {
      expect(ids.add(adhanChannelIdFor(sound.resource)), isTrue,
          reason: '${sound.name}: معرّف قناة مكرر');
    }
    expect(ids, <String>{
      'adhan_makkah',
      'adhan_madinah',
      'adhan_classic',
      'adhan_fajr',
    });
  });

  test('اختيار صوتين ورا بعض ⇒ قناة أذان واحدة بس على الجهاز', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.makkah.name,
    });
    final gateway = await openApp();
    expect(gateway.channels.keys, <String>['adhan_makkah']);

    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.fajr.name,
    });
    final after = await openApp(existing: gateway);

    expect(after.channels, <String, String?>{'adhan_fajr': 'adhan_fajr'},
        reason: 'قناة أذان واحدة بس ظاهرة في إعدادات أندرويد');
    expect(after.deleted, contains('adhan_makkah'));
  });

  test('قايمة النظام فاضية (عيب أندرويد ١٤) ⇒ المسح لسه بيحصل', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.makkah.name,
    });
    // المستخدم جرّب تلات أصوات قبل كده، والقنوات لسه موجودة.
    final store = _AndroidChannels()
      ..listingWorks = false
      ..channels['adhan_makkah'] = 'adhan_makkah'
      ..channels['adhan_madinah'] = 'adhan_madinah'
      ..channels['adhan_classic'] = 'adhan_classic';

    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.fajr.name,
    });
    final after = await openApp(existing: store);

    expect(after.channels, <String, String?>{'adhan_fajr': 'adhan_fajr'},
        reason: 'المسح بقايمة معروفة مش بقايمة النظام');
    expect(
      after.deleted,
      containsAll(<String>['adhan_makkah', 'adhan_madinah', 'adhan_classic']),
    );
  });

  test('الترقية: القناة القديمة `adhan` بالنغمة بتتشال وتتنشئ قناة الصوت',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.makkah.name,
    });
    final legacy = _AndroidChannels()..channels['adhan'] = 'tone_soft';

    final gateway = await openApp(existing: legacy);

    expect(gateway.channels, <String, String?>{'adhan_makkah': 'adhan_makkah'});
    expect(gateway.deleted, <String>['adhan']);
  });

  test('قايمة المعرّفات المعروفة مطابقة لكل أصوات PrayerSound', () {
    expect(
      kKnownAdhanChannelIds.toSet(),
      PrayerSound.values
          .map((sound) => adhanChannelIdFor(sound.resource))
          .toSet(),
      reason: 'أي صوت جديد لازم يتضاف للقايمة وإلا المسح ما هيوصلهوش',
    );
  });

  test(
      'ترقية من test10: صوت محفوظ `soft` + قناة `adhan` ⇒ أذان مكة وقناة واحدة',
      () async {
    // دي حالة جهاز أحمد: test10 حفظت `prayerSound=soft` (الافتراضي وقتها)
    // والقناة القديمة `adhan` اتعملت بالنغمة.
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.soft.name,
    });
    final settings = PrayerSettings();
    await settings.load();
    expect(settings.sound, PrayerSound.makkah,
        reason: 'soft المحفوظ كان الافتراضي مش اختيار، لازم يتحول لأذان مكة');

    await settings.setEnabled(PrayerName.fajr, true);
    final legacy = _AndroidChannels()..channels['adhan'] = 'tone_soft';
    await AdhanScheduler(
      settings: settings,
      gateway: legacy,
      alarms: FakeAdhanAlarms(),
    ).sync(now: beforeFajr);

    expect(legacy.channels, <String, String?>{'adhan_makkah': 'adhan_makkah'},
        reason: 'قناة واحدة اسمها adhan_makkah وبصوت أذان مكة');
    expect(legacy.deleted, contains('adhan'));
  });

  test('التحويل بيحصل مرة واحدة: اختيار النغمة بعد الترقية بيتمسك', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      PrayerSettings.soundKey: PrayerSound.soft.name,
    });
    final first = PrayerSettings();
    await first.load();
    expect(first.sound, PrayerSound.makkah);

    // المستخدم يختار النغمة بنفسه بعد الترقية.
    await first.setSound(PrayerSound.soft);
    final second = PrayerSettings();
    await second.load();
    expect(second.sound, PrayerSound.soft,
        reason: 'اختيار صريح بعد الترقية ما يتمسحش');
  });

  test('حارس: الافتراضي بيشاور على adhan_makkah مش على نغمة', () {
    // لو رجع الافتراضي `soft` بأي طريقة (قيمة الحقل أو `fallback`)، الاختبار
    // ده بيسقط قبل أي بناء أو قياس على جهاز.
    expect(PrayerSound.fallback, PrayerSound.makkah);
    expect(adhanChannelIdFor(PrayerSound.fallback.resource), 'adhan_makkah');
    final settings = PrayerSettings();
    expect(settings.sound, PrayerSound.makkah);
    expect(adhanChannelIdFor(settings.sound.resource), 'adhan_makkah');
  });

  test('مفيش صوت أذان بيستخدم نغمة tone_soft', () {
    for (final sound in PrayerSound.values.where((s) => s.adhan)) {
      expect(sound.resource, startsWith('adhan_'));
      expect(sound.resource, isNot(contains('tone_')));
      expect(adhanChannelIdFor(sound.resource), isNot('adhan_soft'));
    }
  });
}

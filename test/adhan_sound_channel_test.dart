// كل صوت في القائمة ⇒ القناة بتتعاد بالصوت الصح، وكل جدولة بتحمل نفس الصوت.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_adhan_alarms.dart';

class _RecordingGateway
    implements NotificationGateway, NotificationChannelCreator {
  final List<String?> channelSounds = <String?>[];
  final List<String?> scheduledSounds = <String?>[];

  @override
  Future<void> ensureAdhanChannel(String? soundResource) async =>
      channelSounds.add(soundResource);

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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('كل صوت أذان بيوصل للقناة والجدولة زي ما هو', () async {
    final settings = PrayerSettings();
    await settings.load();
    settings.enabled.add(PrayerName.fajr);

    for (final sound in PrayerSound.values) {
      await settings.setSound(sound);
      final gateway = _RecordingGateway();
      final alarms = FakeAdhanAlarms();
      final scheduled = await AdhanScheduler(
        settings: settings,
        gateway: gateway,
        alarms: alarms,
      ).sync(now: DateTime(2026, 12, 17, 4));

      expect(scheduled, greaterThan(0), reason: '${sound.name}: مفيش جدولة');
      expect(gateway.channelSounds, <String?>[sound.resource],
          reason: '${sound.name}: القناة اتعملت بصوت تاني');
      if (sound.adhan) {
        // أذان مسجّل: المنبّه الأصلي هو اللي بيشيل الصوت، ومفيش إشعار مجدول.
        expect(alarms.scheduledResources.toSet(), <String>{sound.resource},
            reason: '${sound.name}: المنبّه الأصلي اتحمل بصوت مختلف');
        expect(gateway.scheduledSounds, isEmpty,
            reason: '${sound.name}: إشعار مجدول جنب المنبّه = إشعارين وصوتين');
      } else {
        expect(gateway.scheduledSounds.toSet(), <String?>{sound.resource},
            reason: '${sound.name}: في إشعار اتحمل بصوت مختلف');
        expect(alarms.scheduled, isEmpty,
            reason: '${sound.name}: نغمة قصيرة مش محتاجة منبّه أصلي');
      }
    }
  });

  test('كل صوت ليه معرّف قناة خاص بيه، والصوت مشتركش', () {
    final ids = <String>{};
    for (final sound in PrayerSound.values) {
      final plan = adhanChannelPlanFor(
        soundResource: sound.resource,
        existingChannelIds: const <String>[],
      );
      expect(plan.create, isTrue);
      // قايمة النظام فاضية ⇒ بنمسح المعرّف القديم `adhan` احتياطيًا (مسح
      // قناة مش موجودة مالوش أثر)، ومفيش أي قناة أذان تانية معروفة بتتشال.
      expect(plan.toDelete, <String>[kLegacyAdhanChannelId]);
      expect(
          plan.channelId, contains(sound.resource.replaceFirst('adhan_', '')),
          reason: '${sound.name}: معرّف القناة لازم يقول الصوت');
      expect(ids.add(plan.channelId), isTrue,
          reason: '${sound.name}: معرّفين قنوات لنفس الصوت');
    }
  });

  test('القناة اللي صوتها صح موجودة ⇒ مفيش أي خطوة', () {
    for (final sound in PrayerSound.values) {
      final id = adhanChannelIdFor(sound.resource);
      final plan = adhanChannelPlanFor(
        soundResource: sound.resource,
        existingChannelIds: <String>[id],
      );
      expect(plan.create, isFalse);
      expect(plan.toDelete, isEmpty);
    }
  });

  test('تغيير الصوت: قناة الصوت الجديد تتنشئ والقديمة تتشال', () {
    final plan = adhanChannelPlanFor(
      soundResource: PrayerSound.fajr.resource,
      existingChannelIds: <String>[
        adhanChannelIdFor(PrayerSound.makkah.resource)
      ],
    );
    expect(plan.channelId, 'adhan_fajr');
    expect(plan.toDelete, <String>['adhan_makkah'],
        reason: 'قناة أذان واحدة بس تفضل ظاهرة للمستخدم');
    expect(plan.create, isTrue);
    expect(PrayerSound.makkah.resource, isNot(PrayerSound.fajr.resource));
  });
}

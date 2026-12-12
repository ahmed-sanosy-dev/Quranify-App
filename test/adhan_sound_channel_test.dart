// كل صوت في القائمة ⇒ القناة بتتعاد بالصوت الصح، وكل جدولة بتحمل نفس الصوت.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      final scheduled =
          await AdhanScheduler(settings: settings, gateway: gateway)
              .sync(now: DateTime(2026, 12, 17, 4));

      expect(scheduled, greaterThan(0), reason: '${sound.name}: مفيش جدولة');
      expect(gateway.channelSounds, <String?>[sound.resource],
          reason: '${sound.name}: القناة اتعملت بصوت تاني');
      expect(gateway.scheduledSounds.toSet(), <String?>{sound.resource},
          reason: '${sound.name}: في إشعار اتحمل بصوت مختلف');
    }
  });

  test('تغيير الصوت بيعمل خطة مسح وإعادة إنشاء، ونفس الصوت ما بيعملش حاجة', () {
    for (final sound in PrayerSound.values) {
      expect(
        adhanChannelPlan(
          existingSound: PrayerSound.soft.resource,
          desiredSound: sound.resource,
        ),
        sound == PrayerSound.soft
            ? isEmpty
            : <AdhanChannelStep>[
                AdhanChannelStep.delete,
                AdhanChannelStep.create,
              ],
        reason: '${sound.name}: أندرويد بيتجاهل تغيير صوت قناة موجودة',
      );
      expect(
        adhanChannelPlan(
          existingSound: sound.resource,
          desiredSound: sound.resource,
        ),
        isEmpty,
      );
    }
  });

  test('صوتين أذان مختلفين ⇒ معرّف القناة نفسه والخطة بتعيد الإنشاء', () {
    final plan = adhanChannelPlan(
      existingSound: PrayerSound.makkah.resource,
      desiredSound: PrayerSound.fajr.resource,
    );
    expect(plan, <AdhanChannelStep>[
      AdhanChannelStep.delete,
      AdhanChannelStep.create,
    ]);
    expect(PrayerSound.makkah.resource, isNot(PrayerSound.fajr.resource));
  });
}

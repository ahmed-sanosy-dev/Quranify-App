// R3-٢ (١١ ديسمبر ٢٠٢٦).
//
// R3-٢: المراجع ما لقاش إعادة جدولة الأذان عند فتح التطبيق: `_init()` كان
// بيحمّل الإعدادات وبس، و`_sync()` كان بيتنادى من _toggle و_pickFromList
// وأزرار الصوت فقط. يعني اللي ظبّط الأذان من يومين وفتح التطبيق النهاردة
// ما كانش بيجدول أيام جديدة. الاختبار ده بيراقب الجدولة وقت الفتح.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeGateway implements NotificationGateway {
  final List<DateTime> scheduled = <DateTime>[];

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
  Future<void> cancelAll() async {}

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {
    scheduled.add(at);
  }

  @override
  Future<void> cancel(int id) async {}
}

/// يسجّل كل نداء جدولة من الشاشة.
class _RecordingScheduler extends AdhanScheduler {
  _RecordingScheduler({required super.settings, required super.gateway});

  int calls = 0;

  @override
  Future<int> sync({DateTime? now}) async {
    calls++;
    return await super.sync(now: now);
  }
}

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{
        'prayerEnabled': <String>['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'],
      }));

  final now = DateTime(2026, 12, 11, 12, 0);

  Future<PrayerSettings> settingsWithAllEnabled() async {
    final settings = PrayerSettings();
    await settings.load();
    for (final name in PrayerName.values) {
      await settings.setEnabled(name, true);
    }
    return settings;
  }
  testWidgets('R3-٢: فتح الشاشة بيعيد جدولة الأذان ويسجّل سطر في الكونسول',
      (tester) async {
    final settings = await settingsWithAllEnabled();
    final gateway = _FakeGateway();
    final scheduler = _RecordingScheduler(settings: settings, gateway: gateway);

    final printed = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) printed.add(message);
      originalDebugPrint(message, wrapWidth: wrapWidth);
    };
    addTearDown(() => debugPrint = originalDebugPrint);

    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      scheduler: scheduler,
      now: now,
    )));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    // ١) الجدولة اتنادت مرة واحدة على الأقل من غير أي لمسة من المستخدم.
    expect(scheduler.calls, greaterThanOrEqualTo(1));

    // ٢) وفيها تنبيهات فعلية للأيام الجاية (٧ أيام × الصلوات اللي لسه جاية).
    expect(gateway.scheduled, isNotEmpty);
    expect(gateway.scheduled.every((at) => at.isAfter(now)), isTrue);

    // ٣) وسطر الإثبات ظاهر في الكونسول.
    expect(
      printed.where((line) => line.contains('[adhan] resync')).toList(),
      isNotEmpty,
      reason: 'مفيش سطر إعادة جدولة في الكونسول: $printed',
    );
  });

}

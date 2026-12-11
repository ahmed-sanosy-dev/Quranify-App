// R3-١ (١١ ديسمبر ٢٠٢٦): تحذير التوقيت كان بيقول «المواقيت محسوبة لمدينة
// رشيد بتوقيت مصر» والأرقام معروضة بتوقيت الرياض. دلوقتي الأرقام بتتعرض
// بتوقيت مصر لما الجهاز في توقيت تاني، والجملة بقت صحيحة.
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
  testWidgets('R3-١: المواقيت بتتعرض بتوقيت مصر لما الجهاز في الرياض',
      (tester) async {
    final settings = await settingsWithAllEnabled();
    final gateway = _FakeGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    // الجهاز في الرياض: اللحظات بتتحول لتوقيت الرياض في الحساب.
    tz.setLocalLocation(tz.getLocation('Asia/Riyadh'));
    addTearDown(() => tz.setLocalLocation(tz.getLocation('Africa/Cairo')));

    final times = settings.today(now);
    final fajrInCairo = PrayerCalculator.labelIn(
      times[PrayerName.fajr]!,
      zone: PrayerCalculator.egyptZone,
    );
    final fajrInRiyadh = PrayerCalculator.label(times[PrayerName.fajr]!);
    // الرياض +٣ ومصر +٢، فالفارق ساعة كاملة.
    expect(fajrInCairo, isNot(fajrInRiyadh));

    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      scheduler: scheduler,
      gateway: gateway,
      now: now,
      deviceZone: 'Asia/Riyadh',
    )));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }

    // الأرقام المعروضة = توقيت مصر، والجملة بتقول كده فعلًا.
    expect(find.text(fajrInCairo), findsOneWidget);
    expect(find.text(fajrInRiyadh), findsNothing);
    expect(find.textContaining('معروضة بتوقيت مصر'), findsOneWidget);
  });
}

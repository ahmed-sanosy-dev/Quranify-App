// لافتة الهجري في شاشة المواقيت بتتبع تاريخ الشاشة نفسه (مش ساعة الجهاز)،
// والتاريخ لازم يطابق إعلان مصر: ١٠ ديسمبر ٢٠٢٦ = ١ رجب، ١١ ديسمبر = ٢ رجب.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _QuietGateway implements NotificationGateway {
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
  }) async {}
  @override
  Future<void> cancel(int id) async {}
  @override
  Future<void> cancelAll() async {}
}

Future<String> bannerLabelFor(WidgetTester tester, DateTime now) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final settings = PrayerSettings();
  await settings.load();
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ar'),
    theme: buildTarteelTheme(
      palette: TarteelTokens.dark,
      brightness: Brightness.dark,
    ),
    home: PrayerTimesPage(
      settings: settings,
      scheduler: AdhanScheduler(settings: settings, gateway: _QuietGateway()),
      now: now,
    ),
  ));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .where((t) => t.contains('هـ'));
  return texts.isEmpty ? '' : texts.first;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('١٠ ديسمبر ٢٠٢٦ = ١ رجب ١٤٤٨', (tester) async {
    final label = await bannerLabelFor(tester, DateTime(2026, 12, 10, 4));
    expect(label, contains('١ رجب'));
    expect(label, contains('١٤٤٨'));
  });

  testWidgets('١١ ديسمبر ٢٠٢٦ = ٢ رجب ١٤٤٨', (tester) async {
    final label = await bannerLabelFor(tester, DateTime(2026, 12, 11, 4));
    expect(label, contains('٢ رجب'));
    expect(label, contains('١٤٤٨'));
  });
}

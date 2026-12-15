// R3-٢: نص إذن المنبّهات الدقيقة لازم يقول الحقيقة الكاملة: الأذان ممكن يتأخر،
// **وبيفضل مجدول**، والاسماح بيه بيخلّيه في وقته بالظبط.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoExactGateway implements NotificationGateway {
  int exactRequests = 0;

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> canScheduleExact() async => false;
  @override
  Future<bool> requestExactAlarmsPermission() async {
    exactRequests++;
    return false;
  }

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  // ١٥ ديسمبر ٢٠٢٦: النص القديم كان بيقول «الأذان لسه مجدول … ممكن يتأخر
  // دقايق»، وده كان بيغطي على نزول صامت لمنبّه غير دقيق. بقى النص بيقول
  // الحقيقة: الأذان مش هيرنّ في وقته لحد ما الإذن يتسمح.
  testWidgets('النص بيقول إن الأذان مش هيرنّ في وقته، والزرار بيطلب الإذن',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = PrayerSettings();
    await settings.load();
    final gateway = _NoExactGateway();

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
          palette: TarteelTokens.dark, brightness: Brightness.dark),
      home: PrayerTimesPage(
        settings: settings,
        now: DateTime(2026, 12, 17, 12),
        gateway: gateway,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('الأذان مش هيرنّ في وقته'), findsOneWidget);
    expect(find.textContaining('لسه مجدول'), findsNothing,
        reason: 'مفيش جدولة غير دقيقة تتنطّى للمستخدم على إنها أذان');

    await tester.tap(find.text('اسمح بالمنبّهات الدقيقة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(gateway.exactRequests, 1,
        reason: 'الزرار لازم يطلب إذن المنبّهات الدقيقة نفسه');
  });
}

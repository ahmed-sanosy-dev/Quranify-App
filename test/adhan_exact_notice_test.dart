// تنبيه «الأذان مش هيرنّ في وقته» — مرة واحدة، وبس لما الأذان مفعّل.
//
// قرار ١٥ ديسمبر ٢٠٢٦: التطبيق ما بينزّلش صامت لمنبّه غير دقيق، فلازم يقول
// للمستخدم. القيود: مفيش تنبيه لو مفيش صلاة مفعّلة، مرة واحدة بعد ما يشوفه،
// وبيرجع مسموح لما يلمس إعداد الأذان.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/adhan_permission_notice.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _DeniedGateway implements NotificationGateway {
  _DeniedGateway();

  static const bool exact = false;
  int exactRequests = 0;

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> requestPermission() async => true;
  @override
  Future<bool> canScheduleExact() async => exact;
  @override
  Future<bool> requestExactAlarmsPermission() async {
    exactRequests++;
    return exact;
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

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('مفيش صلاة مفعّلة ⇒ مفيش تنبيه أصلًا', () async {
    final settings = PrayerSettings();
    await settings.load();
    expect(
      await AdhanPermissionNotice.applies(
          settings: settings, gateway: _DeniedGateway()),
      isFalse,
      reason: 'اللي ما فعّلش أذان ما يتقالهوش حاجة عن الأذان',
    );
  });

  test('أذان مفعّل + إذن مرفوض ⇒ التنبيه بيتعرض مرة واحدة', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setEnabled(PrayerName.fajr, true);
    final gateway = _DeniedGateway();

    expect(
      await AdhanPermissionNotice.shouldShow(
          settings: settings, gateway: gateway),
      isTrue,
    );
    await AdhanPermissionNotice.markSeen();
    expect(
      await AdhanPermissionNotice.shouldShow(
          settings: settings, gateway: gateway),
      isFalse,
      reason: 'شافه وسابه: ما يتكررش عليه',
    );
    await AdhanPermissionNotice.reset();
    expect(
      await AdhanPermissionNotice.shouldShow(
          settings: settings, gateway: gateway),
      isTrue,
      reason: 'لمس إعداد الأذان ⇒ التنبيه مسموح تاني',
    );
  });

  testWidgets('تفعيل أذان والإذن مرفوض ⇒ سطر واحد وزرار في اللحظة',
      (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = PrayerSettings();
    await settings.load();
    final gateway = _DeniedGateway();

    await tester.pumpWidget(MaterialApp(
      theme: buildTarteelTheme(
          palette: TarteelTokens.dark, brightness: Brightness.dark),
      home: PrayerTimesPage(
        settings: settings,
        gateway: gateway,
        now: DateTime(2026, 12, 17, 12),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining(AdhanPermissionNotice.line), findsWidgets,
        reason: 'السطر لازم يبقى في الشاشة اللي بيفعّل منها الأذان');

    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(AdhanPermissionNotice.action), findsWidgets);
    await tester.tap(find.text(AdhanPermissionNotice.action).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(gateway.exactRequests, greaterThanOrEqualTo(1),
        reason: 'الزرار لازم يطلب الإذن نفسه');
  });
}

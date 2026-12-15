// R3-١: «موقعي» — إذن الموقع، أقرب مدينة من القايمة، والإدخال اليدوي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/prayer_location.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSource implements LocationSource {
  _FakeSource({
    required this.permission,
    this.fix,
    this.serviceEnabled = true,
  });

  PrayerLocationPermission permission;
  final GeoFix? fix;
  final bool serviceEnabled;
  int requests = 0;
  int positionCalls = 0;

  @override
  Future<bool> isServiceEnabled() async => serviceEnabled;

  @override
  Future<PrayerLocationPermission> checkPermission() async => permission;

  @override
  Future<PrayerLocationPermission> requestPermission() async {
    requests++;
    return permission;
  }

  @override
  Future<GeoFix?> currentPosition() async {
    positionCalls++;
    return fix;
  }

  @override
  Future<bool> openAppSettings() async => false;
}

void phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// صف «الموقع» بيفتح شيت «تغيير الموقع»، والفعل بيتاختار منه.
Future<void> tapLocationAction(WidgetTester tester, String action) async {
  await tapRow(tester, 'الموقع');
  await tester.pumpAndSettle();
  await tester.tap(find.text(action));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// الشاشة أطول من نافذة الاختبار الافتراضية، فالصفوف تحت محتاجة تمرير.
Future<void> tapRow(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.scrollUntilVisible(finder, 220,
      scrollable: find.byType(Scrollable).first);
  await tester.tap(finder);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Widget host(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('R3-١: إذن مرفوض = مفيش إحداثيات ورسالة توجّه للقايمة اليدوية',
      () async {
    final result = await PrayerLocation(
      source: _FakeSource(permission: PrayerLocationPermission.denied),
    ).locate();

    expect(result.hasFix, isFalse);
    expect(result.status, PrayerLocationStatus.denied);
    expect(result.messageAr, contains('القايمة'));
  });

  test('R3-١: إذن متاح = الإحداثيات بتتحوّل لأقرب مدينة', () async {
    final result = await PrayerLocation(
      source: _FakeSource(
        permission: PrayerLocationPermission.granted,
        fix: const GeoFix(31.2001, 29.9187, accuracyMeters: 8),
      ),
    ).locate();

    expect(result.status, PrayerLocationStatus.granted);
    expect(result.hasFix, isTrue);
    expect(result.city?.nameAr, 'الإسكندرية');
    // الاسم معلومة منفصلة: الرسالة بتقول مصدر الإحداثيات ودقتها، ومش بتدّعي
    // إن مدينة من القايمة هي موقع المستخدم.
    expect(result.messageAr, contains('دقيق'));
    expect(result.messageAr, isNot(contains('أقرب مدينة')));
  });

  test('R3-١: خدمة الموقع مقفولة = مفيش طلب إذن ومفيش استثناء', () async {
    final source = _FakeSource(
      permission: PrayerLocationPermission.granted,
      serviceEnabled: false,
    );
    final result = await PrayerLocation(source: source).locate();

    expect(result.status, PrayerLocationStatus.serviceDisabled);
    expect(source.requests, 0);
    expect(source.positionCalls, 0);
  });

  test('R3-١: الإحداثيات بتتحفظ وتفضل بعد إعادة التشغيل', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(31.2001, 29.9187);

    final reopened = PrayerSettings();
    await reopened.load();

    expect(reopened.usesLocation, isTrue);
    expect(reopened.latitude, closeTo(31.2001, 0.0001));
    expect(reopened.longitude, closeTo(29.9187, 0.0001));
    expect(reopened.effectiveCity.nameAr, 'الإسكندرية');
  });

  testWidgets('R3-١: رفض الإذن بيرجع للقايمة اليدوية برسالة واضحة',
      (tester) async {
    phoneSize(tester);
    final settings = PrayerSettings();
    await settings.load();
    final source = _FakeSource(permission: PrayerLocationPermission.denied);

    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      now: DateTime(2026, 12, 11, 12),
      location: PrayerLocation(source: source),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tapLocationAction(tester, 'استخدم موقع الجهاز');

    expect(find.textContaining('من غير إذن الموقع'), findsOneWidget);
    expect(settings.usesLocation, isFalse);

    // القايمة اليدوية زي ما هي: المدن + الإدخال اليدوي.
    await tapLocationAction(tester, 'اختار مدينة من القايمة');
    expect(find.text('إدخال إحداثيات يدويًا'), findsOneWidget);
    expect(find.text('القاهرة'), findsWidgets);
    expect(find.text('أسوان'), findsWidgets);
  });

  testWidgets('R3-١: الإذن المتاح بيختار أقرب مدينة ويحفظها', (tester) async {
    phoneSize(tester);
    final settings = PrayerSettings();
    await settings.load();
    final source = _FakeSource(
      permission: PrayerLocationPermission.granted,
      fix: const GeoFix(31.2001, 29.9187, accuracyMeters: 8),
    );

    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      now: DateTime(2026, 12, 11, 12),
      location: PrayerLocation(source: source),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tapLocationAction(tester, 'استخدم موقع الجهاز');

    expect(settings.usesLocation, isTrue);
    expect(settings.effectiveCity.nameAr, 'الإسكندرية');
    // صف الموقع بيقول الوضع الحالي، ومفيش إحداثيات خام على الشاشة.
    expect(find.textContaining('موقع الجهاز'), findsWidgets);
    expect(find.textContaining('31.200100'), findsNothing);
  });

  testWidgets('R3-١: الإدخال اليدوي للإحداثيات بيحفظ ويكمل', (tester) async {
    phoneSize(tester);
    final settings = PrayerSettings();
    await settings.load();

    await tester.pumpWidget(host(PrayerTimesPage(
      settings: settings,
      now: DateTime(2026, 12, 11, 12),
      location: PrayerLocation(
        source: _FakeSource(permission: PrayerLocationPermission.denied),
      ),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tapLocationAction(tester, 'إدخال إحداثيات يدويًا');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.enterText(find.byType(TextFormField).first, '24.0889');
    await tester.enterText(find.byType(TextFormField).last, '32.8998');
    await tester.tap(find.text('حفظ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(settings.usesLocation, isTrue);
    expect(settings.effectiveCity.nameAr, 'أسوان');
  });
}

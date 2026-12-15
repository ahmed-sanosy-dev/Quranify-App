// شاشة المواقيت ما تعرضش إحداثيات خام للمستخدم.
//
// كان السطر بيعرض `30.4164، 31.4044` (لونجيتيود قبل لاتيتيود) وده بيانات
// مطوّر مش مستخدم. الإحداثيات بتفضل في التخزين، والشاشة بتعرض اسم المكان.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('مفيش إحداثيات خام على شاشة المواقيت', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(30.4164, 31.4044);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home:
          PrayerTimesPage(settings: settings, now: DateTime(2026, 12, 15, 12)),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // أي إحداثيات بصيغة `30.4164` أو `31.4044` ممنوعة على الشاشة.
    for (final raw in <String>['30.4164', '31.4044', '30.41', '31.40']) {
      expect(find.textContaining(raw), findsNothing,
          reason: 'الإحداثيات الخام ظاهرة للمستخدم: $raw');
    }
    // صف موقع واحد بس، بيقول الوضع الحالي، ومفيش صفوف مكررة.
    expect(find.text('الموقع'), findsOneWidget);
    expect(find.text('موقعي'), findsNothing);
    expect(find.text('تحديد الموقع يدويًا'), findsNothing);

    // الدوس عليه بيفتح الأفعال المتاحة.
    await tester.tap(find.text('الموقع'));
    await tester.pumpAndSettle();
    expect(find.text('تغيير الموقع'), findsOneWidget);
    expect(find.text('استخدم موقع الجهاز'), findsOneWidget);
    expect(find.text('اختار مدينة من القايمة'), findsOneWidget);
    expect(find.text('إدخال إحداثيات يدويًا'), findsOneWidget);
  });
}

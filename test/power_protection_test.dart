// حماية الأذان: استثناء البطارية، التشغيل التلقائي، والحالة بلا وعود.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/notifications/full_screen_intent.dart';
import 'package:quran_fi/services/power_protection.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeGate implements FullScreenIntentGate {
  _FakeGate(this.result);
  final bool result;
  @override
  Future<bool> request() async => result;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> powerCalls;
  late bool ignoringBattery;

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() {
    powerCalls = <MethodCall>[];
    ignoringBattery = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(PowerProtectionClient.channelName),
      (call) async {
        powerCalls.add(call);
        switch (call.method) {
          case 'state':
            return <String, Object?>{
              'ignoringBatteryOptimizations': ignoringBattery,
              'manufacturer': 'Xiaomi',
            };
          default:
            return true;
        }
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel(PowerProtectionClient.channelName), null);
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
        now: DateTime(2026, 12, 15, 12),
        fullScreenGate: _FakeGate(true),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('السطر بيقول «محتاجة تفعيل» لو البطارية مش مستثناة',
      (tester) async {
    await pumpPage(tester);
    expect(find.text('شاشة الأذان'), findsOneWidget);
    expect(find.text('محتاجة تفعيل — اضغط'), findsOneWidget);
  });

  testWidgets('الشيت فيه التلات حمايات وحالة البطارية بالنص الأمين',
      (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();

    expect(find.text('حماية الأذان'), findsOneWidget);
    expect(find.text('شاشة الأذان الكاملة'), findsOneWidget);
    expect(find.text('الأذان في الخلفية'), findsOneWidget);
    // النص الأمين: «ممكن يتقطع» مش وعد بالوصول.
    expect(find.textContaining('الأذان ممكن يتقطع'), findsOneWidget);
    expect(find.text('التشغيل التلقائي'), findsOneWidget);
    expect(find.text('افتح إعدادات التشغيل التلقائي (Xiaomi)'), findsOneWidget);

    // كل بند له شارة حالة ظاهرة.
    expect(find.text('محتاجة تفعيل'), findsOneWidget);
    expect(find.text('اضغط للفحص'), findsNWidgets(2));
  });

  testWidgets('الدوس على «الأذان في الخلفية» بيطلب الاستثناء وبيحدّث الحالة',
      (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الأذان في الخلفية'));
    await tester.pump();
    // الخدمة بقت مستثناة بعد الطلب.
    ignoringBattery = true;
    await tester.pump(const Duration(milliseconds: 300));

    expect(
        powerCalls.map((c) => c.method), contains('requestBatteryExemption'));
    expect(powerCalls.map((c) => c.method), contains('state'));
  });

  testWidgets('الدوس على «التشغيل التلقائي» بيفتح شاشة الشركة', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التشغيل التلقائي'));
    await tester.pump();

    expect(powerCalls.map((c) => c.method), contains('openAutostart'));
  });

  test('النصوص ما بتوعدش بوصول مضمون', () {
    expect(batteryProtectionLabel(true), 'مفعّل');
    expect(batteryProtectionLabel(false), contains('ممكن يتقطع'));
    // حالة مش معروفة ما بتتحولش لـ«مفعّل» ولا لـ«مقفول».
    expect(batteryProtectionLabel(null), 'اضغط للفحص');
    for (final label in <String>[
      batteryProtectionLabel(true),
      batteryProtectionLabel(false),
      batteryProtectionLabel(null),
      autostartLabel('Samsung'),
      autostartLabel(''),
    ]) {
      expect(label.contains('أكيد'), isFalse);
      expect(label.contains('مضمون'), isFalse);
    }
  });
}

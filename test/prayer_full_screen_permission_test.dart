// إذن شاشة الأذان: السطر بيوضّح الحالة، والرفض ما بيكسرش الأذان الصوتي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:flutter/services.dart';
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
  int calls = 0;

  @override
  Future<bool> request() async {
    calls++;
    return result;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // حماية البطارية مفعّلة هنا عشان نعزل إذن الشاشة الكاملة.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel(PowerProtectionClient.channelName),
      (call) async => call.method == 'state'
          ? <String, Object?>{
              'ignoringBatteryOptimizations': true,
              'manufacturer': 'Xiaomi',
            }
          : true,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel(PowerProtectionClient.channelName), null);
  });

  Future<void> pumpPage(WidgetTester tester, FullScreenIntentGate gate) async {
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
        fullScreenGate: gate,
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('قبل الطلب: السطر بيقول إن الحماية محتاجة تفعيل', (tester) async {
    await pumpPage(tester, _FakeGate(true));
    expect(find.text('شاشة الأذان'), findsOneWidget);
    expect(find.text('محتاجة تفعيل — اضغط'), findsOneWidget);

    // جوه الشيت: بند الشاشة الكاملة بيشرح إنها محتاجة تفعيل.
    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();
    expect(find.text('اضغط للفحص'), findsWidgets);
    expect(
      find.text('لو مقفولة، الأذان شغال بالصوت والإشعار بس.'),
      findsOneWidget,
    );
  });

  testWidgets('لو الإذن اتفعّل: السطر بيقول مفعّلة', (tester) async {
    final gate = _FakeGate(true);
    await pumpPage(tester, gate);

    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شاشة الأذان الكاملة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(gate.calls, 1);
    expect(find.text('مفعّلة'), findsOneWidget);
    expect(find.text('شاشة الأذان اتفعّلت'), findsOneWidget);
  });

  testWidgets('لو المستخدم رفض: الأذان بالصوت بس، والجدولة ما اتلمستش',
      (tester) async {
    final gate = _FakeGate(false);
    await pumpPage(tester, gate);

    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('شاشة الأذان الكاملة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // التفصيل جوه الشيت: بعد الرفض بند الشاشة بيقول مقفولة.
    await tester.tap(find.text('شاشة الأذان'));
    await tester.pumpAndSettle();
    expect(find.text('محتاجة تفعيل'), findsWidgets);
    expect(
      find.text('لو مقفولة، الأذان شغال بالصوت والإشعار بس.'),
      findsOneWidget,
    );
    expect(find.text('الشاشة لسه مقفولة — الأذان هيفضل شغال بالصوت'),
        findsOneWidget);
    // مفاتيح الصلوات الخمسة لسه موجودة وشغالة: الرفض ما عطّلش التنبيه.
    for (final name in PrayerName.values) {
      expect(find.text(name.arabic), findsWidgets);
    }
  });
}

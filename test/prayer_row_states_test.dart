// §٢٢ «حالات صف الصلاة — ثلاث، لا اثنتان» (سبيك التصميم سطر ٨٤٧).
//
// المنقضي `text.muted` (الاسم والوقت معًا، بلا شفافية) · القادم `accent` مع
// لافتة «القادمة» · الباقي `text.primary`. **المنقضي بلا أي علامة**: التطبيق
// ما بيعرفش هل المستخدم صلّى، وعلامة الصح ادّعاء عن عبادة.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/notifications/notification_gateway_stub.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

class _FakeAlarms extends AdhanAlarms {
  @override
  Future<bool> canScheduleExact() async => true;
  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String rawResource,
    required String prayer,
    String? recording,
  }) async =>
      true;
  @override
  Future<void> cancel(int id) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // الخطوط الحقيقية: اختبار المسافات (١٧dp) بيقيس عروض نص، وبدون تحميل
    // الخط بيتقاس بخط احتياطي بيختلف بين جهاز وجهاز — والاختبار فشل على CI
    // بسبب ده بالظبط.
    for (final path in <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ]) {
      if (!File(path).existsSync()) continue;
      final loader = FontLoader('IBMPlexSansArabic')
        ..addFont(Future<ByteData>.value(
            ByteData.view(File(path).readAsBytesSync().buffer)));
      await loader.load();
    }
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  /// الصلاة الفايتة والقادمة بيتحددوا من `now`. ٩:٠٠ ص = الفجر فات والقادم الظهر.
  Future<Map<String, Color?>> pumpAt(
    WidgetTester tester,
    TarteelThemeSpec theme,
    DateTime now,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final settings = PrayerSettings();
    await tester.runAsync(settings.load);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
          palette: theme.palette,
          brightness: theme.palette.background.computeLuminance() < 0.5
              ? Brightness.dark
              : Brightness.light),
      home: PrayerTimesPage(
        settings: settings,
        scheduler: AdhanScheduler(
            settings: settings,
            gateway: NoopNotificationGateway(),
            alarms: _FakeAlarms()),
        now: now,
      ),
    ));
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    final colors = <String, Color?>{};
    for (final label in <String>[
      'الفجر',
      'الظهر',
      'العصر',
      'المغرب',
      'العشاء'
    ]) {
      final finder = find.text(label);
      if (finder.evaluate().isEmpty) continue;
      colors[label] = tester.widget<Text>(finder.first).style?.color;
    }
    return colors;
  }

  String hex(Color? c) => c == null
      ? 'null'
      : '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  testWidgets('المنقضي والقادم والعادي — ثلاث حالات بألوان الأدوار',
      (tester) async {
    final theme = kTarteelThemeSet.first;
    final colors = await pumpAt(tester, theme, DateTime(2026, 12, 10, 9));

    expect(colors['الفجر'], theme.palette.mutedText,
        reason: 'الصف المنقضي لازم text.muted');
    expect(colors['الظهر'], theme.palette.accent,
        reason: 'الصف القادم لازم accent');
    expect(colors['العشاء'], theme.palette.text,
        reason: 'الصف العادي لازم text.primary');
    expect(find.text('القادمة'), findsOneWidget,
        reason: 'لافتة واحدة على الصف القادم بس');
  });

  testWidgets('لافتة «القادمة» على سطر الاسم وملاصقة له', (tester) async {
    await pumpAt(tester, kTarteelThemeSet.first, DateTime(2026, 12, 10, 4));
    final badge = tester.getRect(find.text('القادمة'));
    final name = tester.getRect(find.text('الفجر'));
    final gap = name.left - badge.right; // RTL: الاسم يمين اللافتة
    // ignore: avoid_print
    print('BADGE-RECT name=$name badge=$badge gap=${gap.toStringAsFixed(1)}dp');
    expect(gap, greaterThanOrEqualTo(0));
    expect(gap, lessThanOrEqualTo(24),
        reason: 'اللافتة لازم تلزق في الاسم، مش تعوم في نص الصف');
    // نفس سطر الاسم بالظبط: نفس النطاق الرأسي.
    expect((badge.center.dy - name.center.dy).abs(), lessThan(2),
        reason: 'اللافتة بتقول حاجة عن الصلاة، فلازم تبقى على سطر اسمها');
  });

  testWidgets('صف الشروق موجود بين الفجر والظهر', (tester) async {
    await pumpAt(tester, kTarteelThemeSet.first, DateTime(2026, 12, 10, 4));
    final sunrise = find.text('الشروق');
    expect(sunrise, findsOneWidget, reason: 'صف الشروق ناقص من القائمة');
    final fajrY = tester.getRect(find.text('الفجر')).center.dy;
    final sunriseY = tester.getRect(sunrise).center.dy;
    final dhuhrY = tester.getRect(find.text('الظهر')).center.dy;
    expect(sunriseY, greaterThan(fajrY));
    expect(sunriseY, lessThan(dhuhrY));
    // مفيش مفتاح أذان للشروق: ٥ صلوات = ٥ مفاتيح.
    expect(find.byType(Switch), findsNWidgets(5));
  });

  testWidgets('المنقضي بلا أي علامة — لا صحّ ولا نقطة', (tester) async {
    await pumpAt(tester, kTarteelThemeSet.first, DateTime(2026, 12, 10, 9));
    for (final icon in <IconData>[
      Icons.check,
      Icons.check_circle,
      Icons.check_circle_outline,
      Icons.done,
      Icons.circle
    ]) {
      expect(find.byIcon(icon), findsNothing,
          reason: 'علامة على صف الصلاة = ادّعاء عن عبادة المستخدم');
    }
  });

  testWidgets('قياس الألوان في الثيمات الأربعة', (tester) async {
    for (final theme in kTarteelThemeSet) {
      // شجرة جديدة كل ثيم: إعادة الاستخدام بنفس النوع بتخلّي الحالة القديمة
      // تعيش، والقياس بيطلع ألوان الثيم الأول (اتشافت في أول تشغيل).
      await tester.pumpWidget(const SizedBox.shrink());
      final colors = await pumpAt(tester, theme, DateTime(2026, 12, 10, 9));
      // ignore: avoid_print
      print('PRAYER-COLORS ${theme.id}: '
          'past=${hex(colors['الفجر'])} next=${hex(colors['الظهر'])} '
          'rest=${hex(colors['العشاء'])} '
          '| muted=${hex(theme.palette.mutedText)} '
          'accent=${hex(theme.palette.accent)} text=${hex(theme.palette.text)}');
    }
  });
}

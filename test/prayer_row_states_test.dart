// §٢٢ «حالات صف الصلاة — ثلاث، لا اثنتان» (سبيك التصميم سطر ٨٤٧).
//
// المنقضي `text.muted` (الاسم والوقت معًا، بلا شفافية) · القادم `accent` مع
// لافتة «القادمة» · الباقي `text.primary`. **المنقضي بلا أي علامة**: التطبيق
// ما بيعرفش هل المستخدم صلّى، وعلامة الصح ادّعاء عن عبادة.
import 'package:flutter/material.dart';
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

  setUpAll(() {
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

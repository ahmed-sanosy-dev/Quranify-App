// صفحة الإعدادات: مجموعة لكل قسم، والصف الواحد ٥٢ + خط، وآخر صف بلا خط.
//
// كان فيه صفين مختلفين في نفس الصفحة: `settingsTile` المحلي (بيكبر مع السطر
// التوضيحي، من غير قرص، من غير فاصل) و`SwitchListTile` Material لتذكير الورد.
// القرار (١٦ ديسمبر ٢٠٢٦): صف واحد، والحاوية (`SurfaceGroup`) هي اللي بتجمّع.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// مدير صفحات من غير `init()` (بيفتح مشغّل الصوت الحقيقي).
class _NoInitPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump();
    }
  }

  testWidgets('كل صفوف الإعدادات صف واحد ٥٢ + خط، ومجموعة لكل قسم',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }
    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
    if (!getIt.isRegistered<PageManager>()) {
      getIt.registerLazySingleton<PageManager>(() => _NoInitPageManager());
    }
    // شاشة عالية في الاختبار بس: الصفحة طويلة وبتتبني بالتمرير، والمقاس
    // الحقيقي ٣٩٠×٨٤٤ بيتقاس في `surface_audit_390_test` بالصورة.
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // الصفحة لوحدها جوّه MaterialApp: الشريط مش جزء من الاختبار، والمطلوب
    // قياس الصفوف والمجموعات.
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTarteelTheme(
          palette: kMihrabTheme.palette,
          brightness: Brightness.dark,
        ),
        home: const Scaffold(body: SettingsPage()),
      ),
    ));
    await settle(tester);

    // ١) مفيش صف Material قديم في الصفحة.
    final inSettings = find.byType(SettingsPage);
    expect(inSettings, findsOneWidget);
    expect(
        find.descendant(of: inSettings, matching: find.byType(SwitchListTile)),
        findsNothing,
        reason: 'لسه فيه صف Material جوّه صفحة كلها صفوف ٥٢');
    expect(find.descendant(of: inSettings, matching: find.byType(ListTile)),
        findsNothing,
        reason: 'لسه فيه ListTile بارتفاع متغيّر في الإعدادات');

    // ٢) مجموعة لكل قسم. هندسة الفواصل (آخر صف بلا خط) مقيسة في
    // `surface_group_test` على مجموعة مصنوعة، وهنا الصفحة الحقيقية بتتأكد
    // إنها بتستخدم نفس الحاوية.
    final groups =
        find.descendant(of: inSettings, matching: find.byType(SurfaceGroup));
    expect(groups, findsWidgets, reason: 'الإعدادات مش مستخدمة SurfaceGroup');

    // ٣) فيه صفوف من لغة الأسطح فعلًا (مش صفوف Material).
    // ارتفاع الصف الواحد ٥٢ + ١ مقيس في `surface_group_test`، والصفحة
    // الحقيقية على ٣٩٠×٨٤٤ متصوّرة في `surface_audit_390_test`.
    final rows =
        find.descendant(of: inSettings, matching: find.byType(SurfaceRow));
    expect(rows, findsWidgets, reason: 'الإعدادات لسه مش كلها SurfaceRow');

    // ٤) الصف ٥٢، أو ٥٣ لو الفاصل جوّاه.
    for (final row in rows.evaluate()) {
      final h = tester.getSize(find.byWidget(row.widget)).height;
      expect(
        h == SurfaceTokens.rowHeight ||
            h == SurfaceTokens.rowHeight + SurfaceTokens.hairline,
        isTrue,
        reason: 'صف بارتفاع $h مش ٥٢ (${(row.widget as SurfaceRow).title})',
      );
    }
  });
}

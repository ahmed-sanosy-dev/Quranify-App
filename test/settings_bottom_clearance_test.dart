// آخر صف في الإعدادات لازم يبان كامل فوق الشريط العائم لما المستخدم ينزل
// لآخر الصفحة.
//
// ١٥ ديسمبر ٢٠٢٦: في لقطة الشاشة كان صف «المتابعة للسورة اللي بعدها» نصّه تحت
// الشريط، وما كانش واضح إن ده آخر الصفحة ولا فيه مسافة سفلية ناقصة. الاختبار
// ده بينزل لآخر الصفحة ويقيس آخر صف مقابل حد الشريط.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

void main() {
  testWidgets('آخر صف في الإعدادات بيعدّي من فوق الشريط العائم',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }

    final themeProvider = ThemeProvider();
    await tester.runAsync(themeProvider.init);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: kWaraqTheme.themeData,
        home: Scaffold(
          extendBody: true,
          bottomNavigationBar: TarteelBottomNav(
            selectedIndex: 3,
            onSelected: (_) {},
            items: const <TarteelNavItem>[
              TarteelNavItem(
                  tab: TarteelTab.prayerTimes,
                  icon: Icons.access_time,
                  label: 'المواقيت'),
              TarteelNavItem(
                  tab: TarteelTab.mushaf,
                  icon: Icons.menu_book,
                  label: 'المصحف'),
              TarteelNavItem(
                  tab: TarteelTab.qibla, icon: Icons.explore, label: 'القبلة'),
              TarteelNavItem(
                  tab: TarteelTab.settings,
                  icon: Icons.tune,
                  label: 'الإعدادات'),
            ],
          ),
          body: const SettingsPage(),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final l10n = AppLocalizations.of(tester.element(find.byType(SettingsPage)));
    // ننزل لآخر الصفحة: سحبات متتالية لحد ما الموضع يثبت.
    final scrollable = find.byType(Scrollable).first;
    var previous = double.infinity;
    for (var i = 0; i < 25; i++) {
      await tester.drag(scrollable, const Offset(0, -300));
      await tester.pump();
      // «عن التطبيق» موجودة مرتين: عنوان القسم واسم الصف — بنقيس الصف.
      final current = tester.getRect(find.text(l10n.aboutApp).last).top;
      if (current == previous) break;
      previous = current;
    }
    await tester.pump();

    final lastRow = tester.getRect(find.text(l10n.aboutApp).last);
    final navBar = tester.getRect(find.byKey(TarteelBottomNav.barKey));
    expect(lastRow.bottom, lessThanOrEqualTo(navBar.top),
        reason: 'آخر صف (${lastRow.bottom}) لازم يخلص قبل حد الشريط '
            '(${navBar.top}) — ناقص مسافة سفلية');
  });
}

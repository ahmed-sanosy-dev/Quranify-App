// ١٧ ديسمبر ٢٠٢٦: أذان كل صلاة بقى له مفتاح في الإعدادات كمان. الشرط: **نفس**
// PrayerSettings — التغيير من الإعدادات لازم يبان في شاشة المواقيت والعكس.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/prayer_times.dart';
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
  testWidgets('مفتاح أذان الفجر بيغيّر نفس PrayerSettings', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(390, 2400);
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
    if (getIt.isRegistered<PrayerSettings>()) getIt.unregister<PrayerSettings>();
    final prayer = PrayerSettings();
    getIt.registerSingleton<PrayerSettings>(prayer);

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
        home: const Scaffold(body: SettingsPage()),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // الخمسة موجودين.
    for (final name in PrayerName.values) {
      expect(find.text('أذان ${name.arabic}'), findsOneWidget,
          reason: 'مفتاح أذان ${name.arabic} مش موجود');
    }
    expect(prayer.enabled.contains(PrayerName.fajr), isFalse);

    // دوس على مفتاح الفجر.
    await tester.tap(find.text('أذان الفجر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(prayer.enabled.contains(PrayerName.fajr), isTrue,
        reason: 'المفتاح مش بيكتب في PrayerSettings المشترك');
  });
}

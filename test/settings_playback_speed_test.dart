// ١٧ ديسمبر ٢٠٢٦: سرعة التلاوة كان مدخلها الوحيد ورقة في المشغّل. بقى ليها
// صف في الإعدادات، **ونفس الـnotifier** — التست ده بيثبت إن الصف بيقرا من
// المصدر مش من نسخة: تغيير القيمة من مكان تاني بيتغيّر في الصف.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/playback_speed.dart';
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
  testWidgets('صف سرعة التلاوة بيقرا من نفس الـnotifier', (tester) async {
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
    if (getIt.isRegistered<PlaybackSpeedSettings>()) {
      getIt.unregister<PlaybackSpeedSettings>();
    }
    final speed = PlaybackSpeedSettings();
    getIt.registerSingleton<PlaybackSpeedSettings>(speed);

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

    expect(find.text('سرعة التلاوة'), findsOneWidget,
        reason: 'مفيش صف لسرعة التلاوة في الإعدادات');

    // القيمة الابتدائية ١× مقفولة.
    expect(find.textContaining('١×'), findsWidgets);

    // تغيير من مكان تاني (زي ما الورقة في المشغّل بتعمل) لازم يبان هنا.
    await speed.choose(PlaybackSpeed.x15);
    await tester.pump();
    expect(find.textContaining('١٫٥×'), findsWidgets,
        reason: 'الصف مش بيقرا من الـnotifier');
  });
}

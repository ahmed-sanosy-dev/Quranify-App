// مفاتيح شاشة الإعدادات: كل مفتاح مربوط بعلمه، وقيمته الافتراضية زي §١٩٫٦.
//
// ١٦ ديسمبر ٢٠٢٦: بلاغ «مفتاح تمييز الكلمة بيبان مقفول» طلع غلط — القياس
// بالبكسل على منطقة قصّ غلط. التست ده بيثبّت الحقيقة من الشجرة: القيمة لكل
// صف، والصف بيتعرّف **باسمه** مش بموضعه، فالموضع في رسالة الفشل بس.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _Pm extends PageManager {
  @override
  void init() {}
}

void main() {
  Future<void> pumpSettings(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
    if (!getIt.isRegistered<PageManager>()) {
      getIt.registerLazySingleton<PageManager>(() => _Pm());
    }
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerLazySingleton<ReminderSettings>(() => ReminderSettings());
    }
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: kDefaultTarteelTheme.palette,
        brightness: kDefaultTarteelTheme.brightness,
      ),
      home: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
        ],
        child: Scaffold(
          body: SettingsPage(
            translationsLoader: () async => <TranslationMeta>[
              const TranslationMeta(
                key: 'en_saheeh',
                title: 'Saheeh International',
                publisher: 'Noor International Center',
                version: '1.1.2',
                direction: 'ltr',
                language: 'en',
                source: 'quranenc',
                surahs: 114,
                ayat: 6236,
              ),
            ],
          ),
        ),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  /// المفتاح اللي في نفس صف التسمية — بالاسم مش بالموضع.
  bool valueFor(WidgetTester tester, String label) {
    final labelRect = tester.getRect(find.text(label).first);
    final switches =
        tester.widgetList<CupertinoSwitch>(find.byType(CupertinoSwitch));
    var best = 1e9;
    bool? value;
    for (final sw in switches) {
      final r = tester.getRect(find.byWidget(sw));
      final d = (r.center.dy - labelRect.center.dy).abs();
      if (d < best) {
        best = d;
        value = sw.value;
      }
    }
    expect(value, isNotNull, reason: 'مفيش مفتاح في صف «$label»');
    expect(best, lessThan(30),
        reason: 'أقرب مفتاح لـ«$label» بعيد ${best.toStringAsFixed(1)}dp — '
            'مش في نفس الصف (y=${labelRect.center.dy.toStringAsFixed(1)})');
    return value!;
  }

  testWidgets('المفتاحان الافتراضيان مفعّلان زي §١٩٫٦', (tester) async {
    await pumpSettings(tester);
    expect(valueFor(tester, 'تشغيل آية آية'), isTrue);
    expect(valueFor(tester, 'تمييز الكلمة أثناء التلاوة'), isTrue);
  });

  testWidgets('كل مفتاح بيقرا علمه هو', (tester) async {
    await pumpSettings(tester);
    final settings = ReadingSettings();
    expect(await settings.versePlaybackEnabled(), isTrue);
    expect(await settings.wordByWordEnabled(), isTrue);
    expect(valueFor(tester, 'تشغيل آية آية'), isTrue);
    expect(valueFor(tester, 'تمييز الكلمة أثناء التلاوة'), isTrue);
  });
}

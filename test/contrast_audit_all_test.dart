// تدقيق تباين النص على كل سطح ولكل ثيم — أرقام مش انطباع.
//
// القاعدة (WCAG 2.1 AA): أي نص تحت ١٨px محتاج ٤٫٥:١ على الأقل.
// القياس من ستايل الويدجت (مش من البكسل) — السبب مكتوب في
// `test/helpers/contrast.dart`: فحص flutter_test بيغلط على نص عربي صغير.
//
// **حدود الفحص:** بيمسح أول شاشة من كل سطح. الصفحات بتتبني بالتمرير، فالنص
// اللي تحت الطية مش مقاس.
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/radio_page.dart';
import 'package:quran_fi/pages/hadith_page.dart';
import 'package:quran_fi/pages/tasbih_page.dart';
import 'package:quran_fi/pages/asma_allah_page.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/pages/videos_page.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/tafsir_repository.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/contrast.dart';
import 'helpers/fake_audio_handler.dart';

class _SilentSource implements DownloadSource {
  @override
  Stream<DownloadProgress> start({
    required int surahId,
    required int reciterId,
  }) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

/// عميل HTTP وهمي للتفسير: بيرجّع نص ثابت بدل الشبكة.
class _FakeTafsirClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final body = utf8.encode(jsonEncode(<String, String>{
      'text': 'تفسير ميسّر للآية: بيان معنى الكلمات وسبب النزول باختصار، '
          'ومعناه أن العبد يبدأ باسم الله مستعينًا به في قراءته.',
    }));
    return http.StreamedResponse(
      Stream<List<int>>.value(body),
      200,
      headers: <String, String>{'content-type': 'application/json'},
    );
  }
}

class _NoInitPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final rows = <(String, String, ContrastFinding)>[];

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
    if (!getIt.isRegistered<PageManager>()) {
      getIt.registerLazySingleton<PageManager>(() => _NoInitPageManager());
    }
    if (!getIt.isRegistered<TasbihState>()) {
      getIt.registerSingleton<TasbihState>(TasbihState());
    }
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }
    if (!getIt.isRegistered<DownloadManager>()) {
      getIt.registerSingleton<DownloadManager>(
          DownloadManager(source: _SilentSource(), isSupported: false));
    }
  });

  tearDownAll(() {
    final sorted = rows.toList()
      ..sort((a, b) => a.$3.ratio.compareTo(b.$3.ratio));
    final buffer = StringBuffer()
      ..writeln('# تباين النص — كل سطح، كل ثيم')
      ..writeln()
      ..writeln('> الفحص بيغطي **أول شاشة** من كل سطح؛ اللي تحت الطية مش مقاس.')
      ..writeln()
      ..writeln('| السطح | الثيم | النص | fg | bg | الحجم | النسبة | النتيجة |')
      ..writeln('|---|---|---|---|---|---|---|---|');
    for (final (surface, theme, f) in sorted) {
      buffer.writeln('| $surface | $theme | ${f.text} | ${f.fgHex} | '
          '${f.bgHex} | ${f.size.toStringAsFixed(1)} | '
          '${f.ratio.toStringAsFixed(2)} | ${f.pass ? '✅' : '❌'} |');
    }
    final failing = sorted.where((r) => !r.$3.pass).toList();
    buffer
      ..writeln()
      ..writeln('المجموع: ${sorted.length} نص تحت ١٨px، فيهم '
          '${failing.length} فاشل.');
    File('/tmp/contrast_report.md').writeAsStringSync(buffer.toString());
    debugPrint('CONTRAST rows=${sorted.length} fails=${failing.length}');

    // بوابة: أي نص تحت الحد بيفشل البناء.
    expect(
      failing.map((r) => '${r.$1}/${r.$2}: ${r.$3}'),
      isEmpty,
      reason: 'نصوص تحت حد التباين (WCAG AA)',
    );
  });

  final surfaces = <String, Widget Function()>{
    'الإعدادات': () => const Scaffold(body: SettingsPage()),
    'الأذكار': () => const AzkarPage(),
    'التنزيلات': () => const DownloadsPage(),
    'الختمة': () => const KhatmaPage(),
    'مواقيت الصلاة': () => PrayerTimesPage(
          settings: PrayerSettings(),
          now: DateTime(2026, 12, 16, 12),
        ),
    'الإذاعة': () => const RadioPage(),
    'الأحاديث': () => const HadithPage(),
    'السبحة': () => const TasbihPage(),
    'أسماء الله الحسنى': () => const AsmaAllahPage(),
    'المصحف': () => const MushafPage(),
    'التفاسير': () => Scaffold(
          body: TafsirSheet(
            verses: const <QuranVerse>[
              QuranVerse(
                surah: 1,
                ayah: 1,
                uthmani: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                simple: 'بسم الله الرحمن الرحيم',
              ),
            ],
            repository: TafsirRepository(client: _FakeTafsirClient()),
          ),
        ),
    'المصحف (قائمة السور)': () => SurahsPage(
          surahIconKey: GlobalKey(),
          surahs: getIt<PageManager>().surahs,
          isFavoritesPage: false,
          isListView: true,
        ),
    'البحث (صفر نتيجة)': () => SurahsPage(
          surahIconKey: GlobalKey(),
          surahs: const <Surah>[],
          isFavoritesPage: false,
          isListView: true,
          isSearching: true,
        ),
    'عن التطبيق': () => const AboutPage(),
    'تلاوات مرئية': () => const VideosPage(),
  };

  for (final theme in kTarteelThemeSet) {
    for (final entry in surfaces.entries) {
      testWidgets('${entry.key} — ${theme.nameAr}', (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar'),
            theme: buildTarteelTheme(
              palette: theme.palette,
              brightness: theme.brightness,
            ),
            home: entry.value(),
          ),
        ));
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)));
          await tester.pump();
        }

        for (final f in measureContrast(tester, theme.palette.background)) {
          rows.add((entry.key, theme.nameAr, f));
        }
      });
    }
  }
}

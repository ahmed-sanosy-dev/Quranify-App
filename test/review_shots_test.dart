// صور للمراجعة البصرية: الأسطح الجديدة بتترسم PNG بالمقاس اللي أحمد بيقيس
// عليه (٣٩٠×٨٤٤ منطقي، الصورة ٢× = ٧٨٠×١٦٨٨ بكسل) في /tmp/review.
//
// الغرض: إن حد يشوف بعينه شكل الشاشة، مش يقرأ وصف. الاختبار بيفشل على أي
// استثناء رسم (overflow) زي تدقيق الأسطح.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/pages/verse_actions_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/translation_repository.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

const Size kPhone390 = Size(390, 844);
const Key _kShot = Key('shot');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    // الخط العربي مش مربوط في الريبو، فبدون تحميله الصور بتطلع مربعات.
    final font = File('/tmp/f1.ttf');
    if (font.existsSync()) {
      final loader = FontLoader(TarteelTokens.bodyFontFamily)
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
    // أيقونات Material: بدونها الأيقونات بتطلع مربعات في الصور.
    final icons = File(
        '/home/sandbox/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.view(icons.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = kPhone390;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  /// الزمن لازم يتقدّم فعلًا، وإلا انتقالات القوائم والشيتات ما بتخلصش
  /// وبتتصور الشاشة قبل ما تظهر.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Widget host(Widget child) => RepaintBoundary(
        key: _kShot,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          theme: buildTarteelTheme(
            palette: TarteelTokens.dark,
            brightness: Brightness.dark,
          ),
          home: child,
        ),
      );

  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) fail('$name: استثناء أثناء الرسم: $exception');
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_kShot));
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final dir = Directory('/tmp/review');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$name.png')
          .writeAsBytesSync(Uint8List.view(data.buffer));
    });
  }

  void registerAudio() {
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _T());
  }

  testWidgets('صفحة القراءة: ترجمة + تعليم آية ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    final surah = mushaf.surah(112)!;
    // الترجمة من الكاش: الاختبار بيشتغل بدون شبكة، فالترجمة بتتحط قبل الرسم.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      TranslationRepository.cacheKey(20, surah.index),
      <String>[
        'Say, He is Allah, the One.',
        'Allah, the Eternal Refuge.',
        'He neither begets nor is born.',
        'Nor is there to Him any equivalent.',
      ],
    );
    await tester.pumpWidget(host(
      MushafSurahPage(mushaf: mushaf, surah: surah, focusAyah: 2),
    ));
    await settle(tester);

    await tester.tap(find.byTooltip('خيارات السورة'));
    await settle(tester);
    await tester.tap(find.text('عرض الترجمة'));
    await settle(tester);

    await capture(tester, 'reading-translation');
  });

  test('بطاقة مشاركة الآية ١٠٨٠×١٣٥٠', () async {
    final surah = mushaf.surah(16)!;
    final verse = mushaf.versesOf(surah.index).last;
    final bytes = await const VerseImageRenderer()
        .render(verse: verse, surahName: surah.name);
    final dir = Directory('/tmp/review');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/ayah-card.png').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(20000));
  });

  testWidgets('قائمة الآية ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    final surah = mushaf.surah(112)!;
    final verse = mushaf.versesOf(surah.index).first;
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(RepaintBoundary(
      key: _kShot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: navKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: const Scaffold(body: SizedBox.shrink()),
      ),
    ));
    await settle(tester);
    // الشيت بيتفتح مباشرة — من غير زرار وسيط بيبان في الصورة.
    final sheetContext = navKey.currentContext!;
    showModalBottomSheet<void>(
      context: sheetContext,
      backgroundColor: Theme.of(sheetContext).colorScheme.surface,
      isScrollControlled: true,
      builder: (_) => VerseActionsSheet(
        verse: verse,
        surahName: surah.name,
        onPlay: () async {},
        onShareImage: () async {},
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();

    // آخر سطر لازم يبقى جوه الشاشة بهامش تحته، مش ملزوق في الحد.
    final saveRect = tester.getRect(find.text('حفظ'));
    // النص بيقف على ٨٠٩: تحته ٢٠ هامش + ١٤ حشو السطر = ٣٥ بكسل فراغ.
    expect(saveRect.bottom, lessThan(812));
    await capture(tester, 'verse-sheet');
  });

  testWidgets('قائمة خيارات السورة والتكرار ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(
      MushafSurahPage(mushaf: mushaf, surah: mushaf.surah(112)!),
    ));
    await settle(tester);
    await tester.tap(find.byTooltip('خيارات السورة'));
    await settle(tester);
    await tester.pumpAndSettle();
    final lastRect = tester.getRect(find.text('إيقاف تكرار الآية'));
    expect(lastRect.bottom, lessThan(812));
    await capture(tester, 'repeat-menu');
  });

  testWidgets('عن التطبيق: قسم الخطوط ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const AboutPage()));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('خطوط التطبيق'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 120));
    await settle(tester);
    await capture(tester, 'about-fonts');
  });

  testWidgets('مواقيت الصلاة ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(30.4164, 31.4044);
    await tester.pumpWidget(host(
      PrayerTimesPage(settings: settings, now: DateTime(2026, 12, 15, 12)),
    ));
    await settle(tester);
    await capture(tester, 'prayer-times');

    // سطر «شاشة الأذان» تحت الطية، فبنزحزح له ونصوّره لوحده.
    await tester.scrollUntilVisible(
      find.text('شاشة الأذان'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 140));
    await settle(tester);
    await capture(tester, 'prayer-full-screen-row');

    // شيت «حماية الأذان».
    await tester.tap(find.text('شاشة الأذان'));
    await settle(tester);
    await tester.pumpAndSettle();
    await capture(tester, 'adhan-protection');
  });

  testWidgets('إعدادات القراءة داخل الإعدادات ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    registerAudio();
    if (!getIt.isRegistered<ReminderSettings>()) {
      getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    }
    await tester.pumpWidget(RepaintBoundary(
      key: _kShot,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          theme: buildTarteelTheme(
            palette: TarteelTokens.dark,
            brightness: Brightness.dark,
          ),
          // الشاشة في التطبيق بتتحط جوه هيكل فيه Scaffold (الـMaterial من بره).
          home: const Scaffold(body: SettingsPage()),
        ),
      ),
    ));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('تشغيل آية-آية'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    // زحزحة بسيطة لتحت عشان سطر «تشغيل آية-آية» يبان كامل مش مقصوص.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 210));
    await settle(tester);
    await capture(tester, 'reading-settings');
  });
}

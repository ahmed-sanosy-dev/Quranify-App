// صور للمراجعة البصرية: الأسطح الجديدة بتترسم PNG بالمقاس اللي أحمد بيقيس
// عليه (٣٩٠×٨٤٤ منطقي، الصورة ٢× = ٧٨٠×١٦٨٨ بكسل) في /tmp/review.
//
// الغرض: إن حد يشوف بعينه شكل الشاشة، مش يقرأ وصف. الاختبار بيفشل على أي
// استثناء رسم (overflow) زي تدقيق الأسطح.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/components/verse_cell.dart';
import 'package:quran_fi/components/verse_options_card.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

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
    // الخطوط من `assets/fonts` بتاعة التطبيق نفسه — مش من مسار على جهاز
    // المطوّر. قبل كده كان بيقرا `/tmp/f1.ttf` وأيقونات من مسار Flutter
    // المحلي، والاتنين مش موجودين على runner الـCI، فكل صور الأسطح كانت
    // بتطلع مربّعات (tofu) — صورة مش صالحة كدليل بصري.
    const families = <String, List<String>>{
      TarteelTokens.bodyFontFamily: <String>[
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      ],
      'ReemKufi': <String>[
        'assets/fonts/ReemKufi-Regular.ttf',
        'assets/fonts/ReemKufi-Medium.ttf',
      ],
    };
    for (final entry in families.entries) {
      final loader = FontLoader(entry.key);
      for (final path in entry.value) {
        if (!File(path).existsSync()) continue;
        loader.addFont(Future<ByteData>.value(
          ByteData.view(File(path).readAsBytesSync().buffer),
        ));
      }
      await loader.load();
    }
    // أيقونات Material: من SDK نفسه (موجود في كاش Flutter على الـCI).
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final icons = File(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      if (icons.existsSync()) {
        final loader = FontLoader('MaterialIcons')
          ..addFont(Future<ByteData>.value(
            ByteData.view(icons.readAsBytesSync().buffer),
          ));
        await loader.load();
      }
    }
    // المواقيت بتتحسب بالتوقيت المحلي، و`tz.local` في الاختبار بيفضل UTC.
    // النتيجة: صورة «مواقيت الصلاة» كانت بتعرض كل وقت ساعتين بدري (UTC بدل
    // توقيت مصر) — رقم غلط في صورة دليل، مش عيب في التطبيق.
    //
    // الترتيب مهم: `initializeTimeZones()` بيرجّع `tz.local` لـUTC في آخر
    // سطر فيه (`initializeDatabase` بينده `setLocalLocation(_utc)`). والحاسبة
    // بتناديها أول مرة بنفسها. فبنخلّي الحاسبة تناديها الأول (بنداء حساب
    // واحد)، وبعد كده نثبّت توقيت مصر — لو ثبّتناه قبل، النداء الأول بيرجّعه
    // UTC تاني.
    tzdata.initializeTimeZones();
    // لازم ننده دالة بتحضّر قاعدة المناطق (هي اللي بتنادي `_ensureTimeZones`
    // مرة واحدة) قبل ما نثبّت مصر. `timesFor` مش بتناديها — فالتثبيت كان
    // بيضيع أول ما الشاشة ترسم وتنده `label`.
    PrayerCalculator.labelIn(
      DateTime(2026, 12, 15, 12),
      zone: PrayerCalculator.egyptZone,
    );
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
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

  /// صور المراجعة: على القرص في `/tmp/review`، و**برضه في اللوج** على فرع
  /// التدقيق (`GITHUB_REF`) — لأن ملفات الـrunner بتضيع بعد الرن، وكانت
  /// الصور بتتولد وتختفي. الـbase64 مقسّم سطور ١٢٠ حرف زي اختبارات الإطارات.
  final logShots =
      (Platform.environment['GITHUB_REF'] ?? '').contains('player-audit');

  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) fail('$name: استثناء أثناء الرسم: $exception');
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_kShot));
    Uint8List? png;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      png = Uint8List.view(data.buffer);
      final dir = Directory('/tmp/review');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$name.png').writeAsBytesSync(png!);
    });
    if (png == null) return;
    // ignore: avoid_print
    print('shot=$name bytes=${png!.length}');
    if (logShots) {
      final b64 = base64Encode(png!);
      // ignore: avoid_print
      print('B64_BEGIN $name bytes=${png!.length} chars=${b64.length}');
      for (var i = 0; i < b64.length; i += 120) {
        // ignore: avoid_print
        print('B64 ${b64.substring(i, math.min(i + 120, b64.length))}');
      }
      // ignore: avoid_print
      print('B64_END $name');
    }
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
    // الترجمة من الكاش: الاختبار بيشتغل بدون شبكة.
    //
    // كان بيحط الكاش بمفتاح `TranslationRepository.cacheKey` — واجهة قديمة
    // مش اللي الصفحة بتقرا بيها (`TranslationSource.surahCacheKey`)، فالصفحة
    // كانت بتدور وتلاقي فراغ وتقول «التفسير محتاج إنترنت أول مرة» وتقفل
    // الترجمة. الصورة كانت بتطلع من غير ترجمة أصلًا، وده مش دليل على السطح.
    // النص هنا «المختصر في التفسير» الحقيقي لسورة الإخلاص (المصدر نفسه اللي
    // التطبيق بينزّل منه)، مش نص مكتوب بالإيد.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      TranslationSource.surahCacheKey(surah.index),
      jsonEncode(const <Map<String, Object>>[
        <String, Object>{
          'ayah': 1,
          'text': 'قل - أيها الرسول -: هو الله المنفرد بالألوهية، لا إله غيره.',
        },
        <String, Object>{
          'ayah': 2,
          'text': 'هو السيّد الذي انتهى إليه السُّؤْدَد في صفات الكمال والجمال، '
              'الذي تصمد إليه الخلائق.',
        },
        <String, Object>{
          'ayah': 3,
          'text': 'الذي لم يلد أحدًا، ولم يلده أحد، فلا ولد له - سبحانه - '
              'ولا والد.',
        },
        <String, Object>{
          'ayah': 4,
          'text': 'ولم يكن له مماثل في خلقه، ولا نظير في عظمته سبحانه.',
        },
      ]),
    );
    await tester.pumpWidget(host(
      MushafSurahPage(mushaf: mushaf, surah: surah, focusAyah: 2),
    ));
    await settle(tester);

    await tester.tap(find.byTooltip('خيارات السورة'));
    await settle(tester);
    await tester.tap(find.text('عرض الترجمة'));
    await settle(tester);

    // الدليل: نص الترجمة نفسه ظاهر تحت الآية، مش الصفحة فاضية.
    expect(find.textContaining('المنفرد بالألوهية'), findsOneWidget);
    await capture(tester, 'reading-translation');
  });

  test('بطاقة مشاركة الآية ١٠٨٠×١٣٥٠', () async {
    final surah = mushaf.surah(16)!;
    final verse = mushaf.versesOf(surah.index).last;
    final bytes = await VerseImageRenderer(palette: kMihrabTheme.palette)
        .render(verse: verse, surahName: surah.name);
    final dir = Directory('/tmp/review');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    File('${dir.path}/ayah-card.png').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(20000));
  });

  // سطح القراءة الحقيقي: `MushafPagesPage` — اللي بيتفتح من الفهرس ومن
  // الرئيسية. كل صور سطح القراءة كانت بتتعمل من `MushafSurahPage` وهي (وقتها)
  // مش مربوطة بأي مسار، فالصور كانت لسطح مش موجود للمستخدم (مراجعة الأب
  // ٢٤ ديسمبر ٢٠٢٦). الصفحة دي هي السطح اللي أحمد بيشوفه.
  testWidgets('صفحة المصحف (السطح الحقيقي) ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    // الصفحة بتقرا من خدمات مسجّلة (AudioHandler/PageManager) في initState.
    registerAudio();
    final pages = (await tester.runAsync(() async {
      final mushaf = await const QuranRepository().load();
      return MushafPages.load(mushaf: mushaf);
    }))!;
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => ViewShapeProvider())],
      child: RepaintBoundary(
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
          home: MushafPagesPage(
            mushaf: pages.mushaf,
            pages: pages,
            initialPage: 2,
          ),
        ),
      ),
    ));
    await settle(tester);
    expect(find.textContaining('صفحة'), findsWidgets);
    await capture(tester, 'reading-page');
  });

  // ١٦ ديسمبر ٢٠٢٦: كان بيصوّر `VerseActionsSheet` — كلاس ميت اتشال. السطح
  // اللي بيشتغل فعلًا هو `VerseOptionsCard` (§١٩٫٥)، فالإطار اتوجّه ليه بدل
  // ما يتشال: إطار لكلاس مش موجود هو نفس عيب `adhan_screen`.
  // البطاقة بتتصوّر **فوق صفحة القراءة** زي ما بتظهر للمستخدم: الستارة
  // (scrim) والقطع حوالين الآية جزء من الشكل، وصورة بطاقة على خلفية فاضية
  // مش دليل على اللي المستخدم بيشوفه (مراجعة الأب ٢٤ ديسمبر ٢٠٢٦).
  testWidgets('بطاقة خيارات الآية فوق صفحة القراءة ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    // سورة كاملة الصفحة (الملك) مش سورة قصيرة: في الإخلاص الصفحة بتخلص عند
    // الآية الرابعة، فالبطاقة كانت بتقع على فراغ أسود تحتها. صورة السطح لازم
    // تبان على الصفحة اللي المستخدم شايفها فعلًا.
    await tester.pumpWidget(host(
      MushafSurahPage(mushaf: mushaf, surah: mushaf.surah(67)!),
    ));
    await settle(tester);
    // الآية الأولى في الصفحة: بناخد مكانها الحقيقي من الشجرة (مش تخمين
    // إحداثيات) ونفتح البطاقة عليه بنفس المسار اللي التطبيق بيستخدمه.
    final anchor = tester.getRect(find.byType(VerseCell).first);
    unawaited(showVerseOptionsCard(
      tester.element(find.byType(MushafSurahPage)),
      anchor: anchor,
    ));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.text('حفظ'), findsOneWidget);
    expect(find.text('تفسير'), findsOneWidget);
    await capture(tester, 'verse-options-card');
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
    // الرقم نفسه في اللوج: «الشيت بيعدّي» بدون رقم مش دليل.
    //
    // **الحد ده بيتغيّر مع الخط المحمّل.** قبل ما الاختبار يحمّل خطوط
    // التطبيق (setUpAll فوق) كان بيقيس بخط الاختبار الافتراضي وطلع ٨١٦
    // وفشّل — وده رقم مش موجود في التطبيق اللي بيتسلّم. مع `IBMPlexSansArabic`
    // الحقيقي الرقم ٨٠٩. اللي بيشحن هو الرقم التاني، فالاعتماد عليه بس.
    // ignore: avoid_print
    print('sheet_last_bottom=${lastRect.bottom} limit=812 height=844 '
        'font=${TarteelTokens.bodyFontFamily}');
    expect(lastRect.bottom, lessThan(812),
        reason: 'الشيت بيعدّي ٨١٢ — الرقم بيتقاس بخط التطبيق المحمّل في '
            'setUpAll، مش بخط الاختبار الافتراضي');
    await capture(tester, 'repeat-menu');
  });

  // القائمة وهي مضبوطة على ٣: الدليل على إن الخيار الحالي معلّم، مش قائمة
  // عمياء. (كانت بتفضل تقول «تكرار ٣ مرات» بنفس الشكل بعد ما يتضبط.)
  testWidgets('قائمة التكرار مضبوطة على ٣ — ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    registerAudio();
    final handler = getIt<AudioHandler>();
    final player = VersePlayer(
      handler: handler,
      resolveUrl: (s, a) async => Uri.parse('https://example.invalid/a.mp3'),
    )..setRepeat(3);
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    getIt.registerSingleton<VersePlayerService>(
        VersePlayerService(handler: handler, player: player));
    addTearDown(() {
      if (getIt.isRegistered<VersePlayerService>()) {
        getIt.unregister<VersePlayerService>();
      }
    });

    await tester.pumpWidget(host(
      MushafSurahPage(mushaf: mushaf, surah: mushaf.surah(112)!),
    ));
    await settle(tester);
    await tester.tap(find.byTooltip('خيارات السورة'));
    await settle(tester);
    await tester.pumpAndSettle();
    // العلامة على بند ٣ تحديدًا، وبند واحد بس.
    expect(
      find.descendant(
          of: find.byType(ListTile), matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
    await capture(tester, 'repeat-menu-3');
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
    // `setLocation(latitude, longitude)` — الإحداثيات كانت مقلوبة (رشيد
    // 31.4044 شمالًا، 30.4164 شرقًا)، فالشاشة كانت بتقول «الزقازيق».
    await settings.setLocation(31.4044, 30.4164);
    await tester.pumpWidget(host(
      PrayerTimesPage(
        settings: settings,
        // «دلوقتي» بتوقيت مصر كمان، وإلا العدّاد بيتقارن بلحظة UTC فبيطلع
        // رقم مش متسق مع الوقت المعروض (العصر ٢:٣٨ م وباقي ٣٨ دقيقة).
        now: tz.TZDateTime(tz.getLocation('Africa/Cairo'), 2026, 12, 15, 12),
        deviceZone: 'Africa/Cairo',
      ),
    ));
    await settle(tester);
    await capture(tester, 'prayer-times');

    // سطر «شاشة الأذان» تحت الطية، فبنزحزح له ونصوّره لوحده.
    await tester.scrollUntilVisible(
      find.text('شاشة الأذان'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // نكمّل لتحت لحد ما كارت «الصلاة الحالية» يخرج من تحت الـapp bar: صورة
    // فيها كارت مقصوص من فوق مش نضيفة.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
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
      find.text('تشغيل آية آية'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    // زحزحة بسيطة لتحت عشان سطر «تشغيل آية آية» يبان كامل مش مقصوص.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 210));
    await settle(tester);
    await capture(tester, 'reading-settings');
  });
}

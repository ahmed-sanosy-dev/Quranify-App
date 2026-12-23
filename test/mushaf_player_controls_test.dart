// تحكّمات المشغّل: مساحة لمس التكرار، ومدخل التلاوة من رأس صفحة المصحف.
//
// العيب الأول (مقيس في 1.0.10): الطلب في الكود كان ٣٤×٤٨ والناتج ٣٤×٤٠،
// لأن الكارت ٦٢dp والحشوة ضغطته. فالتست بيقيس الناتج من الشجرة مش الطلب.
//
// العيب التاني: مفيش أي طريقة لبدء التلاوة من صفحة §١٩ غير دوسة آية.
import 'dart:io';
import 'dart:typed_data';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/reading_player_card.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// مدير صفحات بيسجّل النداءات من غير صوت.
class _RecordingPageManager extends PageManager {
  int? playedSurahId;

  @override
  Future<bool> playSurahById(int id) async {
    playedSurahId = id;
    return true;
  }

  @override
  Future playSurah(Surah surah) async {
    playedSurahId = surah.id;
  }
}

void main() {
  // الخط الحقيقي لازم يتحمّل: ارتفاع الكارت بقى بييجي من قياس النص الفعلي،
  // وبدون الخط بيقيس بخط احتياطي عريض فيقرر تخطيط فوق بعضه غلط.
  setUpAll(() async {
    for (final family in <String, List<String>>{
      'IBMPlexSansArabic': <String>[
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      ],
    }.entries) {
      final loader = FontLoader(family.key);
      for (final path in family.value) {
        if (!File(path).existsSync()) continue;
        loader.addFont(Future<ByteData>.value(
          ByteData.view(File(path).readAsBytesSync().buffer),
        ));
      }
      await loader.load();
    }
  });

  late FakeAudioHandler handler;
  late _RecordingPageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = _RecordingPageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    // الصفحة بتشترك في حالة التشغيل جوه `_ensureVersePlayer`، فالخدمة لازم
    // تكون مسجّلة زي التطبيق الحقيقي — وإلا التحكّم مايعكسش الحالة.
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    final player = VersePlayer(
      handler: handler,
      resolveUrl: (s, a) async => Uri.parse('https://example.invalid/a.mp3'),
    )..wordByWord = false;
    getIt.registerSingleton<VersePlayerService>(
        VersePlayerService(handler: handler, player: player));
  });

  tearDown(() {
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  });

  Widget wrap(Widget child) {
    final theme = kTarteelThemeSet.first;
    return MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTarteelTheme(
          palette: theme.palette, brightness: theme.brightness),
      home: Scaffold(body: child),
    );
  }

  testWidgets('مساحة لمس التكرار ≥٤٨×٤٨ والكارت لسه ٦٢', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(wrap(Center(
      child: SizedBox(
        width: 358,
        child: ReadingPlayerCard(
          reciterName: 'مشاري راشد العفاسي',
          statusLine: 'الآية ٥ من ٣٠',
          playing: true,
          progress: 0.3,
          onPlayPause: () {},
          onPrevious: () {},
          onNext: () {},
          repeatTimes: 3,
          onRepeat: () {},
        ),
      ),
    )));
    await tester.pump();

    final repeat = find.ancestor(
        of: find.byIcon(Icons.repeat), matching: find.byType(InkResponse));
    expect(repeat, findsOneWidget);
    final size = tester.getSize(repeat.first);
    // ignore: avoid_print
    print('REPEAT_TARGET=$size');
    expect(size.width, greaterThanOrEqualTo(48.0),
        reason: 'عرض مساحة اللمس أقل من ٤٨: $size');
    expect(size.height, greaterThanOrEqualTo(48.0),
        reason: 'ارتفاع مساحة اللمس أقل من ٤٨: $size');
    expect(tester.getSize(find.byType(ReadingPlayerCard)).height,
        ReadingPlayerCard.height,
        reason: 'ارتفاع الكارت لازم يفضل = ReadingPlayerCard.height (٧٠dp)');
  });

  testWidgets('زر التلاوة في الرأس بيبدأ السورة، وبيتحوّل لإيقاف بعد التشغيل',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pages = (await tester.runAsync(() async {
      final mushaf = await const QuranRepository().load();
      return MushafPages.load(mushaf: mushaf);
    }))!;

    await tester.pumpWidget(wrap(MushafPagesPage(
      mushaf: pages.mushaf,
      pages: pages,
      initialPage: 42,
    )));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }

    // التحكّم الأول في رأس الصفحة (قبل التشغيل): بيتلاقى بالبنية مش بالنص.
    final headerControl = find
        .descendant(of: find.byType(AppBar), matching: find.byType(InkWell))
        .first;
    expect(headerControl, findsOneWidget, reason: 'مفيش مدخل تلاوة في الرأس');
    IconData? headerIcon() => tester
        .widget<Icon>(
            find.descendant(of: headerControl, matching: find.byType(Icon)).first)
        .icon;
    expect(headerIcon(), Icons.play_arrow,
        reason: 'قبل التشغيل لازم تبقى أيقونة تشغيل');

    await tester.tap(headerControl);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(pageManager.playedSurahId, 2,
        reason: 'الدوسة لازم تبدأ تلاوة سورة الصفحة (البقرة = ٢)');

    // ولما التشغيل يبدأ، التحكّم يعكس الحالة.
    handler.mediaItem.add(MediaItem(id: '2', title: 'Al-Baqarah'));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updateTime: DateTime(2026, 12, 17, 6),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(headerIcon(), Icons.pause, reason: 'التحكّم لازم يعكس الحالة');
  });

  testWidgets('كارت المشغّل مابيغطيش آخر سطر في الصفحة', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pages = (await tester.runAsync(() async {
      final mushaf = await const QuranRepository().load();
      return MushafPages.load(mushaf: mushaf);
    }))!;

    await tester.pumpWidget(wrap(MushafPagesPage(
      mushaf: pages.mushaf,
      pages: pages,
      initialPage: 42,
    )));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }

    handler.mediaItem.add(MediaItem(id: '2', title: 'Al-Baqarah'));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updateTime: DateTime(2026, 12, 17, 6),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final card = find.byType(ReadingPlayerCard);
    expect(card, findsOneWidget, reason: 'الكارت مش ظاهر أصلًا');
    final cardTop = tester.getTopLeft(card.first).dy;

    // آخر نص في الصفحة: أعمق RichText/Text جوه منطقة النص.
    // نص الصفحة بس: جوه الـPageView، مش سطر «صفحة ٤٢» اللي تحت الكارت.
    double lowestTextBottom = 0;
    final pageTexts = find.descendant(
        of: find.byType(PageView), matching: find.byType(RichText));
    for (final element in pageTexts.evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      if (rect.bottom > lowestTextBottom) lowestTextBottom = rect.bottom;
    }
    // ignore: avoid_print
    print('CARD_TOP=$cardTop LAST_TEXT_BOTTOM=$lowestTextBottom');
    expect(lowestTextBottom, lessThanOrEqualTo(cardTop),
        reason: 'آخر نص ($lowestTextBottom) تحت حافة الكارت ($cardTop)');
  });
}

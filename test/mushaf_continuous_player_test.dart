// الحالة التانية في §١٩٫٤: تلاوة متصلة (السورة كاملة) — مشغّل ظاهر على الصفحة.
//
// العيب اللي بيمنعه: الدوسة على سورة من التبويب بتشغّل الصوت من المشغّل
// الرئيسي، والكارت كان بيقرا من `VersePlayer` بس ⇒ تلاوة شغّالة وشاشة ساكتة.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/reading_player_card.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  late FakeAudioHandler handler;
  late MushafPages pages;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => PageManager());
  });

  tearDown(() {
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // `MushafPages.load` بيستخدم isolate (compute)، فبيتحمّل بره الهارنس.
    pages = (await tester.runAsync(() async {
      final mushaf = await const QuranRepository().load();
      return MushafPages.load(mushaf: mushaf);
    }))!;

    final theme = kTarteelThemeSet.first;
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => ViewShapeProvider())],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTarteelTheme(
            palette: theme.palette, brightness: theme.brightness),
        home: MushafPagesPage(
          mushaf: pages.mushaf,
          pages: pages,
          initialPage: 42,
        ),
      ),
    ));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
  }

  testWidgets('تلاوة متصلة: الكارت بيظهر ومكتوب فيه «متصلة»', (tester) async {
    await pumpPage(tester);

    // قبل أي تشغيل: مفيش كارت.
    expect(find.byType(ReadingPlayerCard), findsNothing,
        reason: 'الكارت مايظهرش على صفحة مفيهاش تشغيل');

    // المشغّل الرئيسي بيبدأ سورة كاملة (زي playSurah من التبويب).
    handler.mediaItem.add(MediaItem(id: '2', title: 'Al-Baqarah'));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: Duration(minutes: 2),
      speed: 1.0,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ReadingPlayerCard), findsOneWidget,
        reason: 'تلاوة شغّالة لازم يبقى ليها كارت على الصفحة');
    expect(find.textContaining('متصلة'), findsOneWidget,
        reason: 'سطر الحالة لازم يقول «متصلة» (§١٩٫٤)');
    expect(find.byIcon(Icons.repeat), findsNothing,
        reason: 'التكرار ميزة آية-آية، مش في الحالة المتصلة');
  });

  testWidgets('تلاوة متصلة وموقوفة: الكارت بيفضل والنص بيقول «موقوفة»',
      (tester) async {
    await pumpPage(tester);

    handler.mediaItem.add(MediaItem(id: '2', title: 'Al-Baqarah'));
    handler.playbackState.add(PlaybackState(
      playing: false,
      processingState: AudioProcessingState.ready,
      speed: 1.0,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ReadingPlayerCard), findsOneWidget,
        reason: 'الكارت بيفضل بعد ما يظهر (مش بيختفي مع الإيقاف)');
    expect(find.textContaining('موقوفة'), findsOneWidget);
  });
}

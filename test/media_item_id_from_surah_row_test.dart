// R2 (١٢ ديسمبر ٢٠٢٦): `mediaItem.id` لازم يبقى فيه رقم السورة بعد ما المستخدم
// يشغّل سورة من صف في قائمة السور — من غير أي ضبط يدوي.
//
// العيب المقيس على الجهاز (pin 755f8e8): التلاوة شغالة (0:11 من 0:46) والشريط
// بيعرض «الفاتحة · مشاري راشد العفاسي»، ومع ذلك:
//   [download] الزر مخفي: مفيش سورة حالية (mediaItem.id=null)
// السبب: المشغّل الحقيقي (MyAudioHandler) بيحط `mediaItem` من
// `currentIndexStream` بس. أول تشغيل بعد فتح التطبيق: حدث الفهرس بيوصل قبل
// ما `sequenceStateStream` يملأ `queue`، فالمستمع بيرجع بدري و`mediaItem`
// يفضل null. الإصلاح: المزامنة من مستمع القائمة كمان (دالة `mediaItemAt`).
//
// الاختبار ده بيمشي مسار المستخدم الحقيقي (`PageManager.playSurah` — اللي صف
// السورة بيناديه) على مشغّل بيبعت الأحداث بنفس ترتيب just_audio: الفهرس الأول
// وبعده القائمة. مفيش `mediaItem.add` يدوي في الاختبار.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/services/audio_handler.dart' show mediaItemAt;
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';
import 'helpers/just_audio_ordering_handler.dart';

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

class _FixedTilawa implements TilawaSource {
  @override
  Future<String> urlFor(
          {required int reciterId, required int surahNumber}) async =>
      'https://example.test/$reciterId/$surahNumber.mp3';
}

void main() {
  late JustAudioOrderingHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = JustAudioOrderingHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(_FixedTilawa());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 7, name: 'مشاري راشد العفاسي');
    // زي main.dart:90 — التطبيق بينادي init() مرة واحدة عند الفتح، وهي اللي
    // بتسجل مستمعي mediaItem (اللي بيغذّوا currentMediaIdNotifier والعنوان).
    pageManager.init();
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    final manager = DownloadManager(source: _SilentSource(), isSupported: true);
    getIt.registerSingleton<DownloadManager>(manager);
    addTearDown(manager.dispose);
  });

  testWidgets('تشغيل سورة من صف: mediaItem.id فيه رقم السورة والزر بيظهر',
      (tester) async {
    final surah = Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');

    // نفس اللي صف السورة بيعمله: pageManager.playSurah(surah).
    await pageManager.playSurah(surah);
    await tester.pump();

    expect(handler.mediaItem.value?.id, '001',
        reason: 'المشغّل لازم يعلن العنصر الحالي بعد أول تشغيل');
    expect(pageManager.currentSurahId, 1);

    // والزر نفسه على الشاشة، بالمسار الحقيقي للصفحة.
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: ViewShapeProvider(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: const SurahPage(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);
  });

  testWidgets('الزر بيظهر لو الصفحة اتبنت قبل ما التلاوة تبدأ (ترتيب المستخدم)',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // ١) المستخدم بيفتح شاشة المشغّل الأول — مفيش تشغيل لسه.
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: ViewShapeProvider(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: const SurahPage(),
      ),
    ));
    await tester.pump();
    expect(find.byTooltip('تنزيل السورة'), findsNothing);

    // ٢) بعدين يدوس تشغيل.
    await pageManager
        .playSurah(Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // ٣) الزر لازم يظهر بتحديث واحد للواجهة.
    expect(pageManager.currentSurahId, 1);
    expect(find.byTooltip('تنزيل السورة'), findsOneWidget);
  });

  test('mediaItemAt بيرجّع العنصر الصح لما القائمة اتأخرت عن الفهرس', () {
    final items = <MediaItem>[
      const MediaItem(id: '001', title: 'الفاتحة'),
      const MediaItem(id: '002', title: 'البقرة'),
    ];
    expect(mediaItemAt(const <MediaItem>[], 0), isNull);
    expect(mediaItemAt(items, 0)?.id, '001');
    expect(mediaItemAt(items, 1)?.id, '002');
    expect(mediaItemAt(items, 5), isNull);
  });
}

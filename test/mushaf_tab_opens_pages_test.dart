// التبويب «المصحف» بيفتح سطح §١٩ (المصحف بالصفحات) على أول صفحة فيها السورة،
// مش سطح السورة المبسّط.
//
// السبب: كان فيه ٣ أسطح قراءة لنفس النص (SurahPage من التبويب،
// MushafSurahPage من فهرس المصحف، MushafPagesPage من زرار «صفحات» والختمة)،
// وواحد بس منهم مطابق للمواصفات. المستخدم مش المفروض يدوّر عليه.
//
// الاختبار بيمسك السلوك (الوجهة + رقم الصفحة) مش شكل الصورة.
// `playSurah` مستهزأة: هي اللي كانت بتعلّق الهارنس لأنها بتحاول تشغيل صوت.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// مدير صفحات بيعدّ النداءات من غير ما يلمس الصوت.
class _CountingPageManager extends PageManager {
  int playSurahCalls = 0;
  int? lastSurahId;

  @override
  Future playSurah(Surah surah) async {
    playSurahCalls++;
    lastSurahId = surah.id;
  }
}

void main() {
  late _CountingPageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = _CountingPageManager();
    getIt.registerSingleton<PageManager>(pageManager);
  });

  tearDown(() {
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  });

  testWidgets('دوسة على سورة من التبويب تفتح سطح §١٩ على صفحتها',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final theme = kTarteelThemeSet.first;
    final surah = Surah(
      id: 2,
      title: 'Al-Baqarah',
      arabicTitle: 'البقرة',
      revelationPlace: 'madinah',
      versesCount: 286,
    );

    // `MushafPages.load` بيستخدم isolate (compute)، وده بيعلّق تحت ساعة
    // التيست. فبنحمّله مرة بره الهارنس وبنحقنه في الصفحة.
    final pages = await tester.runAsync(() => MushafPages.load());

    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => ViewShapeProvider())],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTarteelTheme(
            palette: theme.palette, brightness: theme.brightness),
        home: Scaffold(
          body: SurahsPage(
            surahIconKey: GlobalKey(),
            surahs: [surah],
            isFavoritesPage: false,
            isListView: true,
            pagesLoader: () async => pages!,
          ),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final tile = find.text('البقرة');
    expect(tile, findsWidgets, reason: 'صف السورة مش ظاهر');
    await tester.tap(tile.first);

    // التنقّل محتاج تحميل المصحف من الأصل، فبنلف على الحلقة الحقيقية.
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.byType(MushafPagesPage).evaluate().isNotEmpty) break;
    }

    expect(find.byType(MushafPagesPage), findsOneWidget,
        reason: 'التبويب لازم يفتح سطح §١٩ مش سطح السورة');

    final page = tester.widget<MushafPagesPage>(find.byType(MushafPagesPage));
    expect(page.initialPage, pages!.pageOfVerse(2, 1),
        reason: 'الفتح لازم يكون على أول صفحة فيها السورة');
    expect(page.initialPage, 2, reason: 'أول صفحة في البقرة هي ٢');

    // والسلوك القديم ما ضاعش: تشغيل السورة لسه بيتنادى.
    expect(pageManager.playSurahCalls, 1,
        reason: 'playSurah لازم تتنادى زي الأول');
    expect(pageManager.lastSurahId, 2);
  });
}

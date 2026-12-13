// الودجت بيفتح على الآية نفسها في التشغيل البارد.
//
// العيب (١٣ ديسمبر ٢٠٢٦، قياس المحاكي على `bf61876`): السورة والآية وصلوا للـnative
// (`click intent surah=94 ayah=6`) والتطبيق فتح على الرئيسية. السبب إن الفتح كان
// `push` بعد أول إطار بمفتاح تنقّل ممكن يكون لسه ما اتعلّقش. دلوقتي القراءة
// بتتم قبل `runApp` والصفحة بتتبني مع الـNavigator نفسه، فمفيش توقيت.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// نسخة اختبارية لا تُشغّل مستمعات مشغّل الصوت (تحتاج قنوات منصة حقيقية).
class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  test('تشغيل بارد: صفحة القراءة بتتبني مع الـNavigator على نفس الآية', () {
    final pages =
        tarteelInitialPages(const WidgetVerseTarget(surah: 114, ayah: 3));
    expect(pages, hasLength(2), reason: 'الرئيسية وتحتها صفحة القراءة');
    expect(pages.first, isA<MyHomePage>());
    final mushaf = pages.last as MushafPage;
    expect(mushaf.initialSurah, 114);
    expect(mushaf.initialAyah, 3);
  });

  test('من غير آية مستنية: الرئيسية بس', () {
    final pages = tarteelInitialPages(null);
    expect(pages, hasLength(1));
    expect(pages.single, isA<MyHomePage>());
  });

  testWidgets('التطبيق بيفتح على صفحة القراءة لما الودجت يبعت آية',
      (tester) async {
    // الجولة التعريفية لا تُعرض في الاختبار.
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': false});

    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(
        initialWidgetVerse: WidgetVerseTarget(surah: 114, ayah: 3),
      ),
    ));
    // إطار واحد بس: الصفحة لازم تكون موجودة من غير أي انتظار إضافي.
    await tester.pump();

    final page = tester.widget<MushafPage>(find.byType(MushafPage));
    expect(page.initialSurah, 114);
    expect(page.initialAyah, 3,
        reason: 'التطبيق بيفتح على نفس الآية اللي في الودجت');

    // بنقفل الصفحة عشان تحميل المصحف ما يفضلش شغال لباقي الاختبارات.
    tarteelNavigatorKey.currentState!.pop();
    await tester.pump();
  });
}

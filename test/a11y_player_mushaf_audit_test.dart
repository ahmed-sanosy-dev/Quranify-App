// تدقيق الإتاحة على شاشة المشغّل وشاشة المصحف — نفس أدوات Flutter
// (labeledTapTargetGuideline / androidTapTargetGuideline). بيطبع النتيجة
// ولا بيفشل البناء، عشان يبقى قياس قبل/بعد زي accessibility_audit_test.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// ١٧ ديسمبر ٢٠٢٦: كان بيكتم. كل فحص في `try/catch` بيطبع النتيجة ويعدّي،
/// فالملف ده **مش بوابة** — والـCI فضل أخضر وفيه ٣ عناصر ٢٤×٢٤ وواحد منهم
/// من غير اسم. دلوقتي بيفشل: البوابة اتولّدت خضرا بعد إصلاح العناصر
/// (السابق · التالي · التشغيل · أيقونة الصوت المحيط).
Future<void> audit(WidgetTester tester, String screen) async {
  final guidelines = <String, AccessibilityGuideline>{
    'tap-target-48': androidTapTargetGuideline,
    'labeled': labeledTapTargetGuideline,
  };
  for (final entry in guidelines.entries) {
    await expectLater(tester, meetsGuideline(entry.value),
        reason: 'إتاحة «$screen»: ${entry.key}');
    print('AUDIT $screen ${entry.key} PASS');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late MushafPages pages;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  Widget host(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: child,
      );

  testWidgets('تدقيق الإتاحة: المشغّل', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    final pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');
    pageManager.init();

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final shapes = ViewShapeProvider();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: shapes,
      child: host(const SurahPage()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await audit(tester, 'player');
  });

  testWidgets('تدقيق الإتاحة: المصحف', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester
        .pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    await audit(tester, 'mushaf');
  });
}

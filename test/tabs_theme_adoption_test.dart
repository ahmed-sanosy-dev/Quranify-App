// تبويبا «السور» و«القبلة» بياخدوا ألوان الثيم المختار فعلًا.
//
// الأربعة والستين سطح اللي من غير تصميم لازم على الأقل يتبعوا الثيم، وإلا
// معنى «أربع ثيمات» إن عندنا أربع ثيمات في الشاشات اللي لمحناها بس.
//
// القياس على اللون المرسوم: بنرسم الصفحة في كل ثيم وبنقرا ألوان الـRichText
// والـIcon من الشجرة. الصفحة لازم يكون فيها محتوى — قائمة سور فاضية مابترسمش
// نصوص، فالقياس عليها بيرجّع صفر ويبقى اختبار عن الاختبار مش عن الصفحة.
// فبنمرر السور الـ١١٤ الحقيقية من PageManager.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/qibla_page.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

import 'helpers/fake_audio_handler.dart';

/// ألوان النصوص والأيقونات المرسومة فعلاً في الشجرة.
Set<int> drawnColors(WidgetTester tester) {
  final colors = <int>{};
  // الـRichText بيحمل الستايل المحلول، حتى لو الصفحة سابت اللون يجي من
  // الثيم بدل ما تكتبه في كل Text.
  for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
    final color = rich.text.style?.color;
    if (color != null) colors.add(color.toARGB32());
  }
  for (final icon in tester.widgetList<Icon>(find.byType(Icon))) {
    final color = icon.color;
    if (color != null) colors.add(color.toARGB32());
  }
  return colors;
}

Future<Set<int>> renderIn(
  WidgetTester tester,
  TarteelThemeSpec theme,
  Widget Function() page,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(MultiProvider(
    providers: [ChangeNotifierProvider(create: (_) => ViewShapeProvider())],
    child: MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildTarteelTheme(
        palette: theme.palette,
        brightness: theme.brightness,
      ),
      home: Scaffold(body: page()),
    ),
  ));
  // `MaterialApp` بيحرّك انتقال الثيم، فإطار واحد بيرجّع لون الثيم القديم.
  await tester.pumpAndSettle();
  return drawnColors(tester);
}

/// السور الحقيقية من PageManager (١٤٤ سورة) — القائمة لازم تترسم.
Future<List<Surah>> realSurahs(WidgetTester tester) async {
  if (!getIt.isRegistered<AudioHandler>()) {
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
  }
  if (!getIt.isRegistered<PageManager>()) {
    getIt.registerLazySingleton<PageManager>(() => PageManager());
  }
  final pageManager = getIt<PageManager>();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(seconds: 2));
  });
  return pageManager.surahs;
}

void main() {
  testWidgets('القبلة: كل ثيم بيدي ألوان مختلفة من لوحته', (tester) async {
    final drawn = <String, Set<int>>{};
    for (final theme in kTarteelThemeSet) {
      drawn[theme.id] = await renderIn(tester, theme, () => const QiblaPage());
    }
    final signatures = drawn.values.map((set) => set.join(',')).toSet();
    expect(signatures, hasLength(kTarteelThemeSet.length),
        reason: 'القبلة: ثيمين طلعوا نفس الألوان — الصفحة مش بتقرا الثيم: '
            '${drawn.entries.map((e) => '${e.key}=${e.value.length} لون').join(', ')}');
    for (final theme in kTarteelThemeSet) {
      expect(drawn[theme.id], contains(theme.palette.text.toARGB32()),
          reason: 'القبلة في ${theme.nameAr}: لون النص مش من الثيم');
    }
  });

  testWidgets('السور: كل ثيم بيدي ألوان مختلفة من لوحته', (tester) async {
    final surahs = await realSurahs(tester);
    expect(surahs, isNotEmpty,
        reason: 'السور ما اتحمّلتش — القياس على قائمة فاضية مش بيقيس حاجة');

    final drawn = <String, Set<int>>{};
    for (final theme in kTarteelThemeSet) {
      drawn[theme.id] = await renderIn(
        tester,
        theme,
        () => SurahsPage(
          surahIconKey: GlobalKey(),
          surahs: surahs,
          isFavoritesPage: false,
          isListView: true,
        ),
      );
    }
    final signatures = drawn.values.map((set) => set.join(',')).toSet();
    expect(signatures, hasLength(kTarteelThemeSet.length),
        reason: 'السور: ثيمين طلعوا نفس الألوان — الصفحة مش بتقرا الثيم: '
            '${drawn.entries.map((e) => '${e.key}=${e.value.length} لون').join(', ')}');
    for (final theme in kTarteelThemeSet) {
      expect(drawn[theme.id], contains(theme.palette.text.toARGB32()),
          reason: 'السور في ${theme.nameAr}: لون النص مش من الثيم');
    }
  });
}

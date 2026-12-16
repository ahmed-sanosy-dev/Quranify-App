// تبويبا «السور» و«القبلة» بياخدوا ألوان الثيم المختار فعلًا.
//
// الأربعة والستين سطح اللي من غير تصميم لازم على الأقل يتبعوا الثيم، وإلا
// معنى «أربع ثيمات» إن عندنا أربع ثيمات في الشاشات اللي لمحناها بس.
// القبلة: بيرسمها في كل ثيم ويقرا اللون الفعلي من الشجرة (RichText).
// السور: جسم بلا Scaffold والقائمة الفاضية مابترسمش نصوص، فقياس اللون
// المرسوم بيرجّع صفر. القياس هنا على المصدر (مفيش لون ثابت + القراءة من
// الثيم)، والصورة على الجهاز هي اللي تثبت الشكل.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/qibla_page.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:audio_service/audio_service.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // الصفحة بتقرا الـPageManager من الـlocator زي التطبيق.
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => PageManager());
    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
  });

  /// كل ألوان النصوص اللي الصفحة رسمتها فعليًا.
  ///
  /// مش بنقيس لون الحاوية: بعض الصفحات جسم بس والـScaffold برّه. بنقيس
  /// الألوان اللي الصفحة نفسها حطّتها على النصوص والأيقونات.
  Set<int> drawnColors(WidgetTester tester) {
    final colors = <int>{};
    // الألوان الفعلية المرسومة: الـRichText بيحمل الستايل المحلول، حتى لو
    // الصفحة سابت اللون يجي من الثيم بدل ما تكتبه في كل Text.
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
    await tester.pumpWidget(MaterialApp(
      theme: buildTarteelTheme(
        palette: theme.palette,
        brightness: theme.brightness,
      ),
      home: page(),
    ));
    // `MaterialApp` بيحرّك انتقال الثيم، فإطار واحد بيرجّع لون الثيم القديم.
    await tester.pumpAndSettle();
    return drawnColors(tester);
  }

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

  test('السور: مفيش لون مكتوب بإيد، وكل الألوان من الثيم', () {
    // القياس على مستوى الشجرة: الصفحة جسم بلا Scaffold، والقائمة الفاضية في
    // الاختبار مابترسمش نصوص، فقياس اللون المرسوم بيرجّع صفر. اللي بنقيسه
    // هنا حاجة أضعف وأصدق: مفيش لون ثابت في الملف، وكل لون بيتقرا من الثيم.
    // الصورة على الجهاز هي اللي تثبت الشكل — دي بتثبت المصدر.
    final source = File('lib/pages/surahs_page.dart').readAsStringSync();
    expect(RegExp(r'Color\(0x').hasMatch(source), isFalse,
        reason: 'السور فيها لون مكتوب بإيد، فهي مش هتتبدّل مع الثيم');
    final themeReads = RegExp(r'Theme\.of\(context\)|tarteelPalette')
        .allMatches(source)
        .length;
    expect(themeReads, greaterThanOrEqualTo(5),
        reason: 'الصفحة بتقرا الثيم $themeReads مرة بس — قليل لصفحة كاملة');
  });
}

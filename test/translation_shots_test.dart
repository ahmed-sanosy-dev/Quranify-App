// صور للمراجعة البصرية على «ورق المصحف» (الثيم الفاتح): بطاقة الآية بصف
// الترجمة، وسطح الترجمة على أسوأ حالة ٥٩:٢٣. بتترسم ٣٩٠×٨٤٤ منطقي و٢× بكسل،
// وبتتحفظ في /tmp/review.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/verse_options_card.dart';
import 'package:quran_fi/pages/translation_verse_page.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

void main() {
  const shotKey = Key('shot');

  Widget host(Widget child) => RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTarteelTheme(
            palette: kWaraqTheme.palette,
            brightness: Brightness.light,
          ),
          home: child,
        ),
      );

  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) fail('$name: استثناء أثناء الرسم: $exception');
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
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

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  final metaJson = jsonDecode(
    File('assets/translations/english_saheeh/meta.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final meta = TranslationMeta.fromJson(metaJson);
  final textJson = jsonDecode(
    File('assets/translations/english_saheeh/text.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  Map<String, dynamic> ayahOf(int surah, int ayah) {
    final s = (textJson['surahs'] as List)
            .firstWhere((item) => (item as Map<String, dynamic>)['s'] == surah)
        as Map<String, dynamic>;
    return (s['ayat'] as List)
            .firstWhere((item) => (item as Map<String, dynamic>)['a'] == ayah)
        as Map<String, dynamic>;
  }

  testWidgets('بطاقة الآية بصف الترجمة — ورق المصحف', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(Scaffold(
      backgroundColor: kWaraqTheme.palette.background,
      body: Center(
        child: SizedBox(
          width: 358,
          child: VerseOptionsCard(onPick: (_) {}),
        ),
      ),
    )));
    await tester.pumpAndSettle();
    await capture(tester, 'verse-options-card-parchment');
  });

  testWidgets('سطح الترجمة ٥٩:٢٣ — ورق المصحف', (tester) async {
    await phone(tester);
    final raw = ayahOf(59, 23);
    await tester.pumpWidget(host(TranslationVersePage(
      verse: const QuranVerse(
        surah: 59,
        ayah: 23,
        uthmani:
            'هُوَ اللَّهُ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْمَلِكُ الْقُدُّوسُ السَّلَامُ',
        simple: 'هو الله الذي لا اله الا هو',
      ),
      translated: TranslatedVerse(
        text: raw['t'] as String,
        footnotes: raw['f'] as String?,
      ),
      meta: meta,
      surahName: 'الحشر',
    )));
    await tester.pumpAndSettle();
    await capture(tester, 'translation-surface-59-23-parchment');
  });
}

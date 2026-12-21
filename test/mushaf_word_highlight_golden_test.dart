// ١٧ ديسمبر ٢٠٢٦ — بوابة بصرية لتمييز الكلمة في صفحة المصحف.
//
// بعد إعادة توصيل `_playingWord` (ValueNotifier بدل setState على الصفحة)،
// السؤال اللي لازم يتجاوب بالصورة: **الهايلايت لسه بيترسم زي ما هو؟**
//
// ملاحظة مقاسة: من غير `Scaffold`/`Material`، النص اللي مش عليه style صريح
// بيترسم بنمط خطأ فلاتر (أحمر بخط أصفر تحته) — وده كان بيطلّع الجولدن أحمر
// كله ويوهم بعيب في التطبيق. الهارنس هنا بيعطي النص `Material` زي التطبيق.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_page_text.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const colors = ColorScheme.light(primary: Color(0xFF1E443B));

  // التحميل في setUpAll مش جوه testWidgets: الـfake async بيمنع أي I/O حقيقي
  // والاختبار بيعلّق للأبد بدل ما يفشل.
  late List<QuranVerse> verses;
  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    verses = mushaf.versesOf(2).skip(1).take(4).toList();
    final font = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
    if (font.existsSync()) {
      final loader = FontLoader(TarteelTokens.bodyFontFamily)
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  testWidgets('تمييز الكلمة في الآية — صورة مطابقة للمرجع', (tester) async {
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verses.first.surah, ayah: verses.first.ayah),
      highlightedWord: 3,
      style: VerseHighlightStyle.color,
      wordWashAlpha: 0.15,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFFF8F7EF),
          body: Center(
            child: SizedBox(
              width: 360,
              child: RepaintBoundary(
                child: MushafPageText(
                  spans: built.spans,
                  marks: built.marks,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 20,
                    height: 1.6,
                    color: colors.onSurface,
                  ),
                  textAlign: TextAlign.center,
                  accent: colors.primary,
                  highlightStyle: VerseHighlightStyle.color,
                  washAlpha: 0.15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(MushafPageText),
      matchesGoldenFile('goldens/mushaf_word_highlight.png'),
    );
  });
}

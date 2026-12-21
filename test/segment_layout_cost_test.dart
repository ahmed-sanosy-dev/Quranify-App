// ٢١ ديسمبر ٢٠٢٦ — تكلفة بناء وتخطيط مقطع صفحة المصحف (الخانق المرجّح).
//
// الـANR على الجهاز: خيط main في FlutterJNI.handlePlatformMessage (Dart
// مشغول)، والإطار ٤٩٥٠ms من أول ٥ ثواني تلاوة. القياس هنا بيعزل التكلفة
// الحقيقية: بناء الـspans + `TextPainter.layout` للمقطع كله، على **أطول صفحة
// في المصحف** (٥٥٢ · ١٤٨٥ حرف) — مش على fixture صغير.
//
// القياس في الاختبار مش رقم المحاكي، بس **الترتيب** هو اللي يهم: لو ده
// بيكلف مللي، الخانق في مكان تاني؛ ولو بيكلف مئات، ده هو.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const colors = ColorScheme.dark(primary: Color(0xFF1E443B));

  late MushafPages pages;
  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
    final font = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
    if (font.existsSync()) {
      final loader = FontLoader(TarteelTokens.bodyFontFamily)
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  test('تكلفة بناء + تخطيط أطول مقطع: كلمة-كلمة مقابل بلا تعليم', () {
    // أطول صفحة في المصحف.
    var longest = 1;
    var longestChars = 0;
    for (var i = 1; i <= 604; i++) {
      final chars =
          pages.page(i).verses.fold<int>(0, (sum, v) => sum + v.uthmani.length);
      if (chars > longestChars) {
        longestChars = chars;
        longest = i;
      }
    }
    final verses = pages.page(longest).verses;
    final first = verses.first;

    double run({required bool highlight}) {
      final sw = Stopwatch()..start();
      const ticks = 10;
      for (var i = 0; i < ticks; i++) {
        final built = buildMushafVerseText(
          verses: verses,
          colors: colors,
          fontSize: 20,
          highlighted: highlight ? (surah: first.surah, ayah: first.ayah) : null,
          highlightedWord: highlight ? (i % 5) + 1 : null,
          style: VerseHighlightStyle.color,
          wordWashAlpha: 0.15,
        );
        final painter = TextPainter(
          text: TextSpan(
            children: built.spans,
            style: const TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 20,
              height: 1.6,
            ),
          ),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
        )..layout(maxWidth: 360);
        // نفس اللي الرسّام بيعمله: صناديق الكلمة والآية.
        if (built.marks.word != null) {
          painter.getBoxesForSelection(TextSelection(
            baseOffset: built.marks.word!.start,
            extentOffset: built.marks.word!.end,
          ));
        }
        painter.dispose();
      }
      sw.stop();
      return sw.elapsedMicroseconds / 1000 / ticks;
    }

    final plain = run(highlight: false);
    final withWord = run(highlight: true);
    // ignore: avoid_print
    print('longest_page=$longest chars=$longestChars '
        'segment_plain_ms=${plain.toStringAsFixed(2)} '
        'segment_word_ms=${withWord.toStringAsFixed(2)}');

    expect(withWord, greaterThan(0));
  });
}

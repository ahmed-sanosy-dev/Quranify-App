// قرار المراجعة ١٦ ديسمبر ٢٠٢٦: نص الترجمة ١٤sp بارتفاع سطر ١٫٦، والاختبار
// بيقرا نفس الثابت اللي الواجهة بتقراه — مش رقم مكتوب هنا، وإلا أي تغيير في
// المقاس بيبقى اختبار كدّاب.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/verse_cell.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  const verse = QuranVerse(
    surah: 2,
    ayah: 282,
    uthmani: 'يَا أَيُّهَا الَّذِينَ آمَنُوا',
    simple: 'يا ايها الذين امنوا',
  );

  testWidgets('نص الترجمة ١٤sp وارتفاع السطر ١٫٦', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            child: VerseCell(
              verse: verse,
              translation: 'O you who have believed, when you contract a debt',
            ),
          ),
        ),
      ),
    ));

    final text = tester.widget<Text>(find.byWidgetPredicate((widget) =>
        widget is Text &&
        widget.textSpan != null &&
        widget.textSpan!.toPlainText().contains('O you who have')));
    final spanStyle = text.textSpan!.style;
    expect(spanStyle?.fontSize, TarteelTokens.translationFontSize);
    expect(spanStyle?.height, TarteelTokens.translationLineHeight);
    expect(TarteelTokens.translationFontSize, 14);
    expect(TarteelTokens.translationLineHeight, 1.6);
  });

  testWidgets('الترجمة مش بتتقص: مفيش maxLines ولا ellipsis', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Directionality(
          textDirection: TextDirection.rtl,
          child: SingleChildScrollView(
            child: VerseCell(
              verse: verse,
              translation: 'a' * 600,
            ),
          ),
        ),
      ),
    ));
    final text = tester.widget<Text>(find.byWidgetPredicate((widget) =>
        widget is Text &&
        widget.textSpan != null &&
        widget.textSpan!.toPlainText().contains('aaaa')));
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
  });
}

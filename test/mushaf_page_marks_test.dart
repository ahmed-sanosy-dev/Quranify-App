// أماكن العلامات جوه النص المتصل: الرسّام بيرسم خلفية الكلمة وشريط الهامش من
// الأماكن دي، فلازم تكون مضبوطة على حروف النص نفسه — إزاحة غلط بحرف واحد
// معناها خلفية على كلمة تانية.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_page_text.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<QuranVerse> verses;
  const colors = ColorScheme.light(primary: Color(0xFF1E443B));

  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    verses = mushaf.versesOf(1).take(2).toList();
  });

  String plainText(List<InlineSpan> spans) =>
      spans.whereType<TextSpan>().map((span) => span.text ?? '').join();

  test('مكان الكلمة بيوافق الكلمة نفسها في النص', () {
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verses.first.surah, ayah: verses.first.ayah),
      highlightedWord: 3,
    );
    final text = plainText(built.spans);
    final word = built.marks.word!;
    final slice = text.substring(word.start, word.end);
    expect(slice, verses.first.uthmani.split(' ')[2]);
  });

  test('مكان الآية بيغطي نص الآية كله من غير رقمها', () {
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verses.first.surah, ayah: verses.first.ayah),
    );
    final text = plainText(built.spans);
    final verse = built.marks.verse!;
    expect(text.substring(verse.start, verse.end), verses.first.uthmani);
  });

  test('من غير تعليم مفيش أماكن للرسّام', () {
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: 20,
    );
    expect(built.marks.isEmpty, isTrue);
  });

  test('شكل «هامش» بيسيب النص بلون الصفحة', () {
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verses.first.surah, ayah: verses.first.ayah),
      style: VerseHighlightStyle.margin,
    );
    final verseSpan = built.spans
        .whereType<TextSpan>()
        .firstWhere((span) => span.text == verses.first.uthmani);
    expect(verseSpan.style?.color, isNull);
    expect(built.marks.verse, isNotNull);
  });

  test('شريط الهامش: ٣dp على اليمين، و٧dp فوق أول سطر وتحت آخر سطر', () {
    const pageWidth = 390.0;
    final rect = marginBarRect(
      lines: const <Rect>[
        Rect.fromLTWH(0, 100, 300, 30),
        Rect.fromLTWH(0, 130, 300, 30),
        Rect.fromLTWH(0, 160, 300, 30),
      ],
      pageWidth: pageWidth,
    );
    expect(rect.width, 3);
    // الحرف الأيمن للشريط على ١١dp من حرف الصفحة.
    expect(pageWidth - rect.right, 11);
    expect(pageWidth - rect.left, 14);
    expect(rect.top, 100 - 7);
    expect(rect.bottom, 190 + 7);
  });
}

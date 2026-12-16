// صفحة المصحف: علامة المتابعة نصّها بلون التمييز (§١٩٫٢)، وتمييز الكلمة
// خلفية بلون التمييز + وزن عريض والنص بلون الصفحة (§١٩٫٣). قبل كده كان فيه
// خلفية على الآية كاملة، وده اللي التصميم بيقول إنه غلط.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranVerse verse;
  const colors = ColorScheme.light(primary: Color(0xFF1E443B));

  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    verse = mushaf.versesOf(1).first;
  });

  List<TextSpan> spansOf(List<InlineSpan> spans) =>
      spans.whereType<TextSpan>().toList();

  test('من غير تعليم: الآية span واحد بلون الصفحة من غير خلفية', () {
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
    ));
    expect(spans.first.text, verse.uthmani);
    expect(spans.first.style?.color, isNull);
    expect(spans.first.style?.backgroundColor, isNull);
  });

  test('علامة المتابعة: نص الآية بلون التمييز، من غير خلفية ولا إطار', () {
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
    ));
    expect(spans.first.text, verse.uthmani);
    expect(spans.first.style?.color, colors.primary);
    expect(spans.first.style?.backgroundColor, isNull);
  });

  test('تمييز الكلمة: خلفية بلون التمييز والنص بلون الصفحة والوزن عريض', () {
    final wordCount = verse.uthmani.split(' ').length;
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      highlightedWord: 2,
    )).take(wordCount).toList();

    expect(spans, hasLength(wordCount));
    // النص اتقسّم كلمات، والمسافات محفوظة.
    expect(spans.map((span) => span.text!.trim()).join(' '),
        verse.uthmani.split(' ').join(' '));

    // الآية كلها بنص بلون التمييز، من غير خلفية.
    expect(spans.first.style?.color, colors.primary);
    expect(spans.first.style?.backgroundColor, isNull);

    // الكلمة الجارية بس لها خلفية، ووزنها عريض، ونصها بلون الصفحة.
    final current = spans[1];
    expect(current.style?.backgroundColor, isNotNull);
    expect(current.style?.fontWeight, FontWeight.w700);
    expect(current.style?.color, colors.onSurface);
    expect(spans[0].style?.backgroundColor, isNull);
    expect(spans[2].style?.backgroundColor, isNull);
  });

  test('الكلمة الجارية بس هي اللي عليها خلفية', () {
    final wordCount = verse.uthmani.split(' ').length;
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      highlightedWord: 1,
    )).take(wordCount).toList();
    final withWash =
        spans.where((span) => span.style?.backgroundColor != null).toList();
    expect(withWash, hasLength(1));
    expect(withWash.single, spans.first);
  });

  test('شكل «هامش» بيسيب النص بلون الصفحة (الشريط مكانه برّه النص)', () {
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      style: VerseHighlightStyle.margin,
    ));
    expect(spans.first.style?.color, isNull);
    expect(spans.first.style?.backgroundColor, isNull);
  });

  test('رقم كلمة برّه المدى بيرجع لتعليم الآية كاملة بدل ما يختفي', () {
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      highlightedWord: 999,
    ));
    expect(spans.first.text, verse.uthmani);
    expect(spans.first.style?.color, colors.primary);
  });

  test('الدوس في وضع تمييز الكلمة بيتسجّل مرة واحدة على الآية', () {
    final tapped = <int>[];
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      recognizerFor: (v) =>
          TapGestureRecognizer()..onTap = () => tapped.add(v.ayah),
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      highlightedWord: 2,
    ));
    final withRecognizer =
        spans.where((span) => span.recognizer != null).toList();
    expect(withRecognizer, hasLength(1));
    (withRecognizer.single.recognizer! as TapGestureRecognizer).onTap!();
    expect(tapped, <int>[verse.ayah]);
  });
}

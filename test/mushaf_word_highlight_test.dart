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

  // ٢١ ديسمبر ٢٠٢٦: الغسيل بقى طبقة واحدة من الرسّام (٠٫١٥). خلفية الـspan
  // كانت بتتطبع فوقه فتخلي الألفا ~٠٫٤٥ والكلمة مش مقروءة — فاتشالت.
  test('تمييز الكلمة: وزن عريض ونص بلون الصفحة، والغسيل من الرسّام مش الـspan', () {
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

    // الكلمة الجارية بس وزنها عريض ونصها بلون الصفحة، ومن غير خلفية على
    // الـspan (الغسيل بيرسمه الرسّام).
    final current = spans[1];
    expect(current.style?.backgroundColor, isNull);
    expect(current.style?.fontWeight, FontWeight.w700);
    expect(current.style?.color, colors.onSurface);
    expect(spans[0].style?.backgroundColor, isNull);
    expect(spans[2].style?.backgroundColor, isNull);
  });

  test('الكلمة الجارية بس هي اللي وزنها عريض (ومفيش خلفية على أي span)', () {
    final wordCount = verse.uthmani.split(' ').length;
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      highlightedWord: 1,
    )).take(wordCount).toList();
    expect(spans.where((s) => s.style?.backgroundColor != null), isEmpty);
    final bold = spans
        .where((s) => s.style?.fontWeight == FontWeight.w700)
        .toList();
    expect(bold, hasLength(1));
    expect(bold.single, spans.first);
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

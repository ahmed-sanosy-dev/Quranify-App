// وضع كلمة-كلمة في صفحة المصحف: الكلمة اللي بتتقرا لوحدها بتاخد خلفية أقوى،
// وباقي الآية بتفضل معلَّمة بخلفية أهدى. قبل كده كان فيه آية كاملة بس.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';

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

  test('من غير تعليم: الآية span واحد بنصها كامل', () {
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
    ));
    expect(spans.first.text, verse.uthmani);
    expect(spans.first.style?.backgroundColor, isNull);
  });

  test('وضع كلمة-كلمة: الكلمة الجارية لوحدها بخلفية أقوى', () {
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

    final alpha =
        spans.map((span) => span.style?.backgroundColor?.a ?? 0).toList();
    expect(alpha[1], greaterThan(alpha[0]),
        reason: 'الكلمة الجارية لازم تكون أغمق من باقي الآية');
    expect(alpha[0], greaterThan(0),
        reason: 'باقي الآية بيفضل معلَّم عشان المستخدم يشوف مكانه');
  });

  test('الكلمة الجارية بس هي اللي أغمق', () {
    final wordCount = verse.uthmani.split(' ').length;
    final spans = spansOf(mushafVerseSpans(
      verses: <QuranVerse>[verse],
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verse.surah, ayah: verse.ayah),
      highlightedWord: 1,
    )).take(wordCount).toList();
    final alpha =
        spans.map((span) => span.style?.backgroundColor?.a ?? 0).toList();
    expect(alpha.first, alpha.reduce((a, b) => a > b ? a : b));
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
    expect(spans.first.style?.backgroundColor, isNotNull);
  });

  test('الدوس في وضع كلمة-كلمة بيتسجّل مرة واحدة على الآية', () {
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

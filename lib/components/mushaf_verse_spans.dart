import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// نص آيات الصفحة زي المصحف: متصل، ورقم كل آية بالأرقام العربية في آخرها.
///
/// برّه الودجت عشان التعليل (خلفية الآية، وكلمة-كلمة) يتّختبر من غير ما نبني
/// الصفحة كلها بمشغّل صوت وشبكة.
///
/// [interactive] = false وقت قياس الارتفاع: المستمعات بتتعمل للعرض بس.
/// [highlighted] = الآية اللي بتتقرا، و[highlightedWord] = رقم الكلمة جواها
/// (١ = أول كلمة) في وضع كلمة-كلمة.
/// مكان الآية والكلمة الجارية داخل النص المتصل (بالفهرس على النص كله).
///
/// الرسّام بياخد الأماكن دي ويرسم بيها خلفية الكلمة وشريط الهامش، لأن
/// `TextSpan` مابيدعمش حشوة ولا نصف قطر — والحشوة هي اللي بتبعد الخلفية عن
/// الحركات فوق الحروف وتحتها.
class MushafVerseMarks {
  const MushafVerseMarks({
    this.verse,
    this.word,
    this.ranges = const <String, ({int start, int end})>{},
  });

  /// مكان كل آية في النص المتصل، مفتاحه «سورة:آية».
  ///
  /// بيتستعمل وقت الدوس: البطاقة بتتثبّت تحت الآية الملموسة، فمحتاجة مكانها.
  final Map<String, ({int start, int end})> ranges;

  /// بداية ونهاية نص الآية المعلَّمة.
  final ({int start, int end})? verse;

  /// بداية ونهاية الكلمة الجارية جوه الآية.
  final ({int start, int end})? word;

  bool get isEmpty => verse == null && word == null;

  ({int start, int end})? rangeOf(int surah, int ayah) =>
      ranges['$surah:$ayah'];
}

/// نفس `mushafVerseSpans` بس بترجّع كمان أماكن الآية والكلمة للرسّام.
({List<InlineSpan> spans, MushafVerseMarks marks}) buildMushafVerseText({
  required List<QuranVerse> verses,
  required ColorScheme colors,
  required double fontSize,
  bool interactive = true,
  TapGestureRecognizer? Function(QuranVerse verse)? recognizerFor,
  ({int surah, int ayah})? highlighted,
  int? highlightedWord,
  VerseHighlightStyle style = VerseHighlightStyle.color,
  double wordWashAlpha = 0.15,
}) {
  final spans = <InlineSpan>[];
  ({int start, int end})? verseMark;
  ({int start, int end})? wordMark;
  final ranges = <String, ({int start, int end})>{};
  var offset = 0;

  void add(InlineSpan span, int length) {
    spans.add(span);
    offset += length;
  }

  for (final verse in verses) {
    final marked = highlighted != null &&
        highlighted.surah == verse.surah &&
        highlighted.ayah == verse.ayah;
    final markedWord = marked ? highlightedWord : null;
    final words =
        markedWord == null ? const <String>[] : verse.uthmani.split(' ');
    final verseStart = offset;
    final marker = style == VerseHighlightStyle.margin
        ? null
        : TextStyle(color: colors.primary);
    if (markedWord != null && markedWord >= 1 && markedWord <= words.length) {
      // ٢١ ديسمبر ٢٠٢٦ — المستخدم: «الكلمة المظللة مش مقروءة». السبب كان
      // طبقتين فوق بعض: خلفية الـTextSpan (مربوطة بصندوق الحرف) + مستطيل
      // الرسّام، فالألفا بتبقى ~٠٫٤٥ وأزرق مشبع. الطبقة هنا اتشالت، والغسيل
      // الوحيد بقى من الرسّام على ٠٫١٥ — الكلمة تفضل مقروءة زي اللي جنبها.
      final current = TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      );
      for (var i = 0; i < words.length; i++) {
        final last = i == words.length - 1;
        final text = last ? words[i] : '${words[i]} ';
        final start = offset;
        add(
          TextSpan(
            text: text,
            style: i == markedWord - 1 ? current : marker,
            recognizer:
                interactive && i == 0 ? recognizerFor?.call(verse) : null,
          ),
          text.length,
        );
        if (i == markedWord - 1) {
          wordMark = (start: start, end: start + words[i].length);
        }
      }
    } else {
      add(
        TextSpan(
          text: verse.uthmani,
          style: marked ? marker : null,
          recognizer: interactive ? recognizerFor?.call(verse) : null,
        ),
        verse.uthmani.length,
      );
    }
    ranges['${verse.surah}:${verse.ayah}'] = (start: verseStart, end: offset);
    if (marked) verseMark = (start: verseStart, end: offset);
    final number = '\u2060\uFD3F${arabicDigits(verse.ayah)}\uFD3E ';
    add(
      TextSpan(
        text: number,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: fontSize * 0.72,
          color: colors.primary,
        ),
      ),
      number.length,
    );
  }
  return (
    spans: spans,
    marks: MushafVerseMarks(
      verse: verseMark,
      word: wordMark,
      ranges: ranges,
    ),
  );
}

List<InlineSpan> mushafVerseSpans({
  required List<QuranVerse> verses,
  required ColorScheme colors,
  required double fontSize,
  bool interactive = true,
  TapGestureRecognizer? Function(QuranVerse verse)? recognizerFor,
  ({int surah, int ayah})? highlighted,
  int? highlightedWord,
  VerseHighlightStyle style = VerseHighlightStyle.color,
  double wordWashAlpha = 0.15,
}) {
  final spans = <InlineSpan>[];
  for (final verse in verses) {
    final marked = highlighted != null &&
        highlighted.surah == verse.surah &&
        highlighted.ayah == verse.ayah;
    final markedWord = marked ? highlightedWord : null;
    final words =
        markedWord == null ? const <String>[] : verse.uthmani.split(' ');
    // علامة المتابعة (§١٩٫٢): نص الآية بلون التمييز، من غير خلفية ولا إطار.
    // وتمييز الكلمة (§١٩٫٣): غسيل واحد خفيف (٠٫١٥) من الرسّام + وزن عريض،
    // والنص بلون الصفحة. مفيش خلفية على الـTextSpan — كانت بتضاعف الطبقة
    // وتخلي الكلمة مش مقروءة (٢١ ديسمبر ٢٠٢٦).
    final marker = style == VerseHighlightStyle.margin
        ? null
        : TextStyle(color: colors.primary);
    if (markedWord != null && markedWord >= 1 && markedWord <= words.length) {
      final rest = marker;
      // ٢١ ديسمبر ٢٠٢٦ — المستخدم: «الكلمة المظللة مش مقروءة». السبب كان
      // طبقتين فوق بعض: خلفية الـTextSpan (مربوطة بصندوق الحرف) + مستطيل
      // الرسّام، فالألفا بتبقى ~٠٫٤٥ وأزرق مشبع. الطبقة هنا اتشالت، والغسيل
      // الوحيد بقى من الرسّام على ٠٫١٥ — الكلمة تفضل مقروءة زي اللي جنبها.
      final current = TextStyle(
        color: colors.onSurface,
        fontWeight: FontWeight.w700,
      );
      for (var i = 0; i < words.length; i++) {
        final last = i == words.length - 1;
        spans.add(TextSpan(
          text: last ? words[i] : '${words[i]} ',
          style: i == markedWord - 1 ? current : rest,
          // المستمع على أول جزء بس، وإلا بيتسجّل أكتر من مرة لنفس الآية.
          recognizer: interactive && i == 0 ? recognizerFor?.call(verse) : null,
        ));
      }
    } else {
      spans.add(TextSpan(
        text: verse.uthmani,
        style: marked ? marker : null,
        recognizer: interactive ? recognizerFor?.call(verse) : null,
      ));
    }
    // بلا مسافة قبل الرقم: رقم الآية يلزم آخر كلمة بدل ما ينزل سطر لوحده
    // (كان بيحصل في أطول صفحة، ٥٥٢).
    spans.add(TextSpan(
      text: '\u2060\uFD3F${arabicDigits(verse.ayah)}\uFD3E ',
      style: TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: fontSize * 0.72,
        color: colors.primary,
      ),
    ));
  }
  return spans;
}

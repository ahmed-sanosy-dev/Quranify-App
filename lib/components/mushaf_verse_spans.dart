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
List<InlineSpan> mushafVerseSpans({
  required List<QuranVerse> verses,
  required ColorScheme colors,
  required double fontSize,
  bool interactive = true,
  TapGestureRecognizer? Function(QuranVerse verse)? recognizerFor,
  ({int surah, int ayah})? highlighted,
  int? highlightedWord,
  VerseHighlightStyle style = VerseHighlightStyle.color,
  double wordWashAlpha = 0.26,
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
    // وتمييز الكلمة (§١٩٫٣): خلفية بلون التمييز بشفافية + وزن عريض، والنص
    // بيرجع للون الصفحة عشان ما ي dissolve جوه الخلفية.
    final marker = style == VerseHighlightStyle.margin
        ? null
        : TextStyle(color: colors.primary);
    if (markedWord != null && markedWord >= 1 && markedWord <= words.length) {
      final rest = marker;
      final current = TextStyle(
        backgroundColor: colors.primary.withValues(alpha: wordWashAlpha),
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

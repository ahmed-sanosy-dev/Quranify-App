import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/reading_settings.dart';

/// نص صفحة المصحف مع العلامات اللي وراه.
///
/// ليه رسّام ومش `TextStyle.backgroundColor`: الحركات في النص العثماني بتطلع
/// فوق الحروف وبتنزل تحتها، وخلفية مربوطة على صندوق النص بتلمسها أو تقصّها —
/// على صفحة مصحف ده مش تمييز، ده خرم. الرسّام بيرسم مستطيل مدوّر بحشوة،
/// والآية نفسها بتاخد لون التمييز، وشريط الهامش بيتحسب من صناديق أسطر الآية
/// (نفس الحاجة في وضع الصفحات وفي شاشة السورة).
/// هندسة شريط الهامش (§١٩٫٢ + قرار المراجعة ١٦ ديسمبر): ٣dp عرضًا، حرفه
/// الأيمن على ١١dp من حرف الصفحة (يعني من ١٤ لـ١١ من اليمين)، جوه الهامش
/// وبرّه عمود النص (٢٢dp)، وبيطلع ٧dp فوق أول سطر و٧dp تحت آخر سطر.
///
/// على اليمين مش الشمال: الصفحة RTL والعين بتبدأ كل سطر من اليمين، فالشريط
/// بيقف جنب أول كلمة في كل سطر من أسطر الآية. الرسمات كانت معكوسة، واتصلحت.
const double kMarginBarWidth = 3;
const double kMarginBarEnd = 11;
const double kMarginBarOverhang = 7;
const double kMarginBarRadius = 2;
const double kMarginBarAlpha = 0.85;

Rect marginBarRect({required List<Rect> lines, required double pageWidth}) {
  final top = lines.first.top - kMarginBarOverhang;
  final bottom = lines.last.bottom + kMarginBarOverhang;
  return Rect.fromLTRB(
    pageWidth - kMarginBarEnd - kMarginBarWidth,
    top,
    pageWidth - kMarginBarEnd,
    bottom,
  );
}

class MushafPageText extends StatelessWidget {
  const MushafPageText({
    super.key,
    required this.spans,
    required this.marks,
    required this.style,
    required this.textAlign,
    required this.accent,
    required this.highlightStyle,
    required this.washAlpha,
    this.textKey,
  });

  final List<InlineSpan> spans;
  final MushafVerseMarks marks;
  final TextStyle style;
  final TextAlign textAlign;
  final Color accent;
  final VerseHighlightStyle highlightStyle;
  final double washAlpha;

  /// مفتاح النص نفسه (الاختبارات القديمة بتقيس النص من المفتاح ده).
  final Key? textKey;

  /// آخر مستطيلات كلمات اتحسبت من `TextPainter` — للاختبار بس.
  @visibleForTesting
  static List<Rect>? debugLastWordRects;

  /// نفس الحكاية للآية كاملة (مستطيلات الأسطر) — بصمة أوسع من كلمة واحدة.
  @visibleForTesting
  static List<Rect>? debugLastVerseRects;

  /// عدّاد بناء للاختبار: كام مرة اتبنى نص الآية.
  @visibleForTesting
  static int debugBuilds = 0;

  @override
  Widget build(BuildContext context) {
    debugBuilds++;
    final text = Text.rich(
      key: textKey,
      TextSpan(children: spans, style: style),
      textAlign: textAlign,
      textDirection: TextDirection.rtl,
    );
    if (marks.isEmpty) return text;
    return LayoutBuilder(builder: (context, constraints) {
      final width = constraints.maxWidth;
      final painter = TextPainter(
        text: TextSpan(children: spans, style: style),
        textAlign: textAlign,
        textDirection: TextDirection.rtl,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width);
      final rects = _rectsFor(painter);
      // ١٧ ديسمبر ٢٠٢٦: مرجع للاختبار — نفس المستطيلات اللي الرسّام بيرسمها
      // بالحرف. الغرض: أي تغيير في مكان الهايلايت (٠٫٥px وأكتر) يتلقط رقميًا
      // قبل ما يبان في صورة. مفيش أي أثر على التخطيط.
      debugLastWordRects = List<Rect>.unmodifiable(rects.word);
      debugLastVerseRects = List<Rect>.unmodifiable(rects.lines);
      return CustomPaint(
        painter: _MarksPainter(
          wordRects: rects.word,
          lineRects: rects.lines,
          accent: accent,
          washAlpha: washAlpha,
          showWash: highlightStyle != VerseHighlightStyle.margin,
          showMargin: highlightStyle == VerseHighlightStyle.margin ||
              highlightStyle == VerseHighlightStyle.both,
          width: width,
        ),
        child: text,
      );
    });
  }

  ({List<Rect> word, List<Rect> lines}) _rectsFor(TextPainter painter) {
    List<Rect> boxesFor(({int start, int end})? range) {
      if (range == null || range.end <= range.start) return const <Rect>[];
      final boxes = painter.getBoxesForSelection(TextSelection(
        baseOffset: range.start,
        extentOffset: range.end,
      ));
      return boxes
          .map((box) => Rect.fromLTRB(box.left, box.top, box.right, box.bottom))
          .toList();
    }

    return (word: boxesFor(marks.word), lines: boxesFor(marks.verse));
  }
}

class _MarksPainter extends CustomPainter {
  _MarksPainter({
    required this.wordRects,
    required this.lineRects,
    required this.accent,
    required this.washAlpha,
    required this.showWash,
    required this.showMargin,
    required this.width,
  });

  final List<Rect> wordRects;
  final List<Rect> lineRects;
  final Color accent;
  final double washAlpha;
  final bool showWash;
  final bool showMargin;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    if (showWash) {
      final paint = Paint()..color = accent.withValues(alpha: washAlpha);
      for (final rect in wordRects) {
        // الحشوة: ٤dp أفقي زي §١٩٫٣، و٢dp رأسي عشان الحركات اللي فوق الحرف
        // وتحت النازل ما تلمسش حدود الخلفية.
        final padded = Rect.fromLTRB(
          rect.left - 4,
          rect.top - 2,
          rect.right + 4,
          rect.bottom + 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(padded, const Radius.circular(6)),
          paint,
        );
      }
    }
    if (showMargin && lineRects.isNotEmpty) {
      // شريط الهامش: عرض ٣dp، بلون التمييز بشفافية ٠٫٨٥، نصف قطر ٢dp،
      // وبيطلع وينزل ٧dp عن أسطر الآية. الحافة بتفضل على مستوى السطر مش
      // على مستوى الحروف — الرسمة قالت كده عن قصد، وتقطيعها لكل سطر بيكلّف
      // قياس نص لكل آية في سورة ٢٨٦ آية عشان شريط أعرج.
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          marginBarRect(lines: lineRects, pageWidth: width),
          const Radius.circular(kMarginBarRadius),
        ),
        Paint()..color = accent.withValues(alpha: kMarginBarAlpha),
      );
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.wordRects != wordRects ||
      old.lineRects != lineRects ||
      old.accent != accent ||
      old.washAlpha != washAlpha ||
      old.showWash != showWash ||
      old.showMargin != showMargin ||
      old.width != width;
}

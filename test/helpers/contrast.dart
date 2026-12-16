// قياس تباين النص من **ستايل الويدجت** مش من البكسل.
//
// ليه مش `textContrastGuideline` بتاع flutter_test: الفحص ده بياخد لون النص
// من أكثر بكسل متكرر جوه مستطيل النص، فعلى نص عربي ١١px/٧٠٠ عامود الحرف
// عرضه بكسل واحد ومفيش بكسل بيوصل للتغطية الكاملة — القراءة الغالبة بتطلع
// ~٤٠٪ من اللون، والفحص بيحسبها كنص أغمق ٦٠٪ ويرمي نسبة غلط.
//
// اتقاس بالفعل (١٦ ديسمبر ٢٠٢٦، رأس قسم «الثيم» على ليلة المحراب): الستايل
// `#9bb0aa` كامل التعتيم، والنسبة الحقيقية ٨٫٣٤، والفحص طلع ٢٫١٨ — لأنه لقى
// أكتر بكسل `#3f4e4a` (٤٠٪ تغطية). فحص بيفشل غلط أخطر من مفيش فحص.
//
// الطريقة هنا: لون النص بعد دمج `DefaultTextStyle`، والخلفية من أقرب حاوية
// مصمتة فوقه، ونسبة WCAG من الاتنين.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// نتيجة نص واحد.
class ContrastFinding {
  ContrastFinding({
    required this.text,
    required this.fg,
    required this.bg,
    required this.size,
  });

  final String text;
  final Color fg;
  final Color bg;
  final double size;

  double get ratio => contrastRatio(fg, bg);

  /// حد WCAG AA: ٤٫٥ تحت ١٨px، و٣ من ١٨px وطالع.
  double get required => size >= 18 ? 3.0 : 4.5;

  bool get pass => ratio >= required;

  String get fgHex => hex(fg);
  String get bgHex => hex(bg);

  @override
  String toString() =>
      '«$text» $fgHex على $bgHex = ${ratio.toStringAsFixed(2)} '
      '(المطلوب $required، الحجم ${size.toStringAsFixed(1)})';
}

/// نسبة التباين بمعادلة WCAG 2.1.
double contrastRatio(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

String hex(Color c) {
  int b(double v) => (v * 255).round().clamp(0, 255);
  return '#${b(c.r).toRadixString(16).padLeft(2, '0')}'
      '${b(c.g).toRadixString(16).padLeft(2, '0')}'
      '${b(c.b).toRadixString(16).padLeft(2, '0')}';
}

double _luminance(Color c) {
  double ch(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

/// كل نص تحت ١٨px في الشجرة، بنسبته.
///
/// `fallbackBackground` بيستخدم لما مفيش حاوية مصمتة فوق النص.
List<ContrastFinding> measureContrast(
  WidgetTester tester,
  Color fallbackBackground,
) {
  final out = <ContrastFinding>[];
  final seen = <String>{};
  for (final element in tester.allElements) {
    final widget = element.widget;
    if (widget is! Text) continue;
    final data = widget.data;
    if (data == null || data.trim().isEmpty) continue;

    final style = DefaultTextStyle.of(element).style.merge(widget.style);
    final color = style.color;
    final size = style.fontSize;
    if (color == null || size == null) continue;
    if (size >= 18) continue;

    final render = element.renderObject;
    if (render == null || !render.attached) continue;
    if (render.paintBounds.isEmpty) continue;

    final bg = _backgroundOf(element) ?? fallbackBackground;
    final fg = color.a >= 1 ? color : Color.alphaBlend(color, bg);

    final key = '$data|${fg.toARGB32()}|${bg.toARGB32()}|$size';
    if (!seen.add(key)) continue;

    out.add(ContrastFinding(
      text: data.length > 28 ? '${data.substring(0, 28)}…' : data,
      fg: fg,
      bg: bg,
      size: size,
    ));
  }
  return out;
}

/// أقرب خلفية مصمتة فوق العنصر.
Color? _backgroundOf(Element element) {
  Color? found;
  element.visitAncestorElements((ancestor) {
    final w = ancestor.widget;
    if (w is Container) {
      if (w.color != null && w.color!.a >= 1) {
        found = w.color;
        return false;
      }
      final d = w.decoration;
      if (d is BoxDecoration &&
          d.gradient == null &&
          d.color != null &&
          d.color!.a >= 1) {
        found = d.color;
        return false;
      }
    } else if (w is ColoredBox) {
      if (w.color.a >= 1) {
        found = w.color;
        return false;
      }
    } else if (w is Material) {
      if (w.color != null && w.color!.a >= 1) {
        found = w.color;
        return false;
      }
    } else if (w is DecoratedBox) {
      final d = w.decoration;
      if (d is BoxDecoration &&
          d.gradient == null &&
          d.color != null &&
          d.color!.a >= 1) {
        found = d.color;
        return false;
      }
    }
    return true;
  });
  return found;
}

/// كل نص عربي أصغر من `min` — حارس قاعدة «مفيش عربي تحت ١١px».
///
/// القاعدة مكتوبة في السبيك ومخالَبة في ١٤ ملف قبل ١٦ ديسمبر ٢٠٢٦؛ من غير
/// توأم في الكود هتفضل حبر.
int countArabicTexts(WidgetTester tester) {
  final arabic = RegExp(r'[\u0600-\u06FF]');
  var n = 0;
  for (final element in tester.allElements) {
    final w = element.widget;
    if (w is! Text) continue;
    final d = w.data;
    if (d == null || !arabic.hasMatch(d)) continue;
    final render = element.renderObject;
    if (render == null || !render.attached || render.paintBounds.isEmpty) {
      continue;
    }
    n++;
  }
  return n;
}

List<String> smallArabicTexts(WidgetTester tester, {double min = 11}) {
  final out = <String>[];
  final seen = <String>{};
  final arabic = RegExp(r'[\u0600-\u06FF]');
  for (final element in tester.allElements) {
    final widget = element.widget;
    if (widget is! Text) continue;
    final data = widget.data;
    if (data == null || !arabic.hasMatch(data)) continue;
    final style = DefaultTextStyle.of(element).style.merge(widget.style);
    final size = style.fontSize;
    if (size == null || size >= min) continue;
    final render = element.renderObject;
    if (render == null || !render.attached || render.paintBounds.isEmpty) {
      continue;
    }
    final label = data.length > 24 ? '${data.substring(0, 24)}…' : data;
    if (!seen.add('$label@$size')) continue;
    out.add('«$label» ${size.toStringAsFixed(1)}px');
  }
  return out;
}

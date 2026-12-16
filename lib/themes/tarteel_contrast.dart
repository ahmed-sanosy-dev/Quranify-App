import 'dart:math' as math;

import 'package:flutter/material.dart';

/// تباين النص: حساب النسبة، واختيار لون مقروء بدل التخمين.
///
/// السبب (١٦ ديسمبر ٢٠٢٦): العدّاد التنازلي في المواقيت كان مكتوب بلون
/// التمييز جوّه قرص **مصبوغ بنفس لون التمييز**، فالنسبة على ورق المصحف طلعت
/// ٤٫٣٢ والمطلوب ٤٫٥ — وعلى ثيمين تانيين ٣٫٢٦ و٣٫٧٧. اللون «الصح» مش إحساس،
/// ده أول مرشّح بيعدّي ٤٫٥ على الخلفية اللي هو قاعد عليها فعلًا.
class TarteelContrast {
  const TarteelContrast._();

  /// نسبة التباين بمعادلة WCAG 2.1.
  static double ratio(Color a, Color b) {
    final la = _luminance(a);
    final lb = _luminance(b);
    final hi = math.max(la, lb);
    final lo = math.min(la, lb);
    return (hi + 0.05) / (lo + 0.05);
  }

  /// أول لون من `candidates` بيعدّي `min` على `background`، وإلا الأقرب.
  static Color readableOn(
    Color background,
    List<Color> candidates, {
    double min = 4.5,
  }) {
    var best = candidates.first;
    var bestRatio = ratio(best, background);
    for (final c in candidates) {
      final r = ratio(c, background);
      if (r >= min) return c;
      if (r > bestRatio) {
        best = c;
        bestRatio = r;
      }
    }
    return best;
  }

  static double _luminance(Color c) {
    double ch(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

/// تباين النص: حساب النسبة، واختيار لون مقروء بدل التخمين.
///
/// **القاعدة اللي اتولدت من العيب ده (١٦ ديسمبر ٢٠٢٦):** النص بيتلوّن بدور
/// من **وظيفته**، وعمره ما بيتلوّن بلون الخلفية اللي هو قاعد عليها.
///
/// * جوّه سطح مصبوغ بالتمييز → `on.accent`.
/// * على سطح عادي → `text.primary` أو `text.secondary`.
///
/// اللي حصل مرتين في يوم واحد: العدّاد التنازلي كان `primary` على قرص
/// `primary` (٤٫٣٢ / ٣٫٢٦ / ٣٫٧٧)، وشيب الأحاديث المختار كان `surface` على
/// نفس العيلة (١٫٠٠). الاتنين نفس الغلطة: لون من عيلة الخلفية.
///
/// `readableOn` **حارس مش ميكانيزم**: لو الكود اضطُر يستخدمه، يبقى فيه زوج
/// توكنز غلط يستاهل يتصلّح مش يتخطّى — فبيطبع تحذير.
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
      if (r >= min) {
        if (c != candidates.first) {
          // وصلنا هنا يعني المرشّح الأول (التوكن المقصود) ما عدّاش.
          debugPrint('⚠️ TarteelContrast.readableOn: '
              '${_hex(candidates.first)} مش بيعدّي $min على ${_hex(background)} '
              '— استُخدم بديل. ده زوج توكنز محتاج يتصلّح مش يتخطّى.');
        }
        return c;
      }
      if (r > bestRatio) {
        best = c;
        bestRatio = r;
      }
    }
    return best;
  }

  static String _hex(Color c) {
    int b(double v) => (v * 255).round().clamp(0, 255);
    return '#${b(c.r).toRadixString(16).padLeft(2, '0')}'
        '${b(c.g).toRadixString(16).padLeft(2, '0')}'
        '${b(c.b).toRadixString(16).padLeft(2, '0')}';
  }

  static double _luminance(Color c) {
    double ch(double v) => v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
  }
}

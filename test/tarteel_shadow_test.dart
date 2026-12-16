// الظل بيتحسب من سطوع الخلفية — مش جدول أرقام لكل ثيم.
//
// المعادلة من المصمّم (١٦ ديسمبر ٢٠٢٦):
//   L = 0.2126R + 0.7152G + 0.0722B
//   t = clamp((L - 0.01) / 0.89, 0, 1)
//   alpha = 0.50 - 0.40t · blur = 44 - 20t · offsetY = 20 - 12t
//   color = rgba(overlayInk, alpha) · shadowSm = ×0.7
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_shadow.dart';

void main() {
  const ink = Color(0xFFFFFFFF);
  final dark = kMihrabTheme.palette.background;
  final light = kWaraqTheme.palette.background;

  test('سطوع خلفيات الثيمات الأربعة مقيس من الهيكس الحقيقي', () {
    // الأرقام دي محسوبة من `app_themes.dart` مش من الذاكرة: ليلة المحراب
    // L≈0.060، ورق المصحف L≈0.934. (المصمّم قال ٠٫٠٠٩ و٠٫٨٦١ — دي بتاعة
    // `bg.deep` في جدول التوكنز، مش خلفية الشاشة في التطبيق.)
    expect(TarteelShadow.luminanceOf(dark), closeTo(0.0597, 0.002));
    expect(TarteelShadow.luminanceOf(light), closeTo(0.9344, 0.002));
  });

  test('أغمق خلفية = أقوى ظل، وأفتح خلفية = أخف ظل', () {
    final night = TarteelShadow.of(dark, ink);
    final paper = TarteelShadow.of(light, ink);

    // الغامق: t≈0.056 → alpha 0.478 · blur 42.9 · y 19.3.
    expect(night.color.a, closeTo(0.50 - 0.40 * 0.056, 0.005));
    expect(night.blurRadius, closeTo(44 - 20 * 0.056, 0.5));
    expect(night.offset.dy, closeTo(20 - 12 * 0.056, 0.5));

    // الفاتح: t=1 (الحد الأقصى) → alpha 0.10 · blur 24 · y 8 بالظبط.
    expect(TarteelShadow.tOf(light), 1.0);
    expect(paper.color.a, closeTo(0.10, 0.001));
    expect(paper.blurRadius, 24);
    expect(paper.offset.dy, 8);

    expect(paper.blurRadius, lessThan(night.blurRadius));
    expect(paper.color.a, lessThan(night.color.a));
  });

  test('الظل الصغير = نفس المعادلة × ٠٫٧', () {
    final big = TarteelShadow.of(dark, ink);
    final small = TarteelShadow.of(dark, ink, small: true);
    expect(small.color.a, closeTo(big.color.a * 0.7, 0.001));
    expect(small.blurRadius, closeTo(big.blurRadius * 0.7, 0.001));
    expect(small.offset.dy, closeTo(big.offset.dy * 0.7, 0.001));
  });

  test('مفيش ظل مصمت مكتوب برقم بره الثيمات', () {
    // القاعدة: أي ظل بيتحسب. أي `Color(0x...)` بره `lib/themes` رجوع للعيب.
    final hits = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.startsWith('lib/themes/')) continue;
      if (entity.readAsStringSync().contains('Color(0x')) hits.add(entity.path);
    }
    expect(hits, isEmpty,
        reason: 'لون مكتوب برقم بره الثيمات: ${hits.join(', ')}');
  });

  test('التلات أنصاف أقطار بالوظيفة: ١٦ جوّه الصفحة، ٢٠ عائم، ٢٢ التنقل', () {
    expect(SurfaceTokens.radiusGroup, 16);
    expect(SurfaceTokens.radiusContent, 16);
    expect(SurfaceTokens.radiusReading, 20);
    expect(SurfaceTokens.radiusChrome, 22);
  });
}

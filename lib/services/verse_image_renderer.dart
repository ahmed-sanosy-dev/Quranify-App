import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// يرسم بطاقة آية كصورة PNG (١٠٨٠×١٣٥٠) تتنشر كصورة مش كنص.
///
/// بنرسم بالـCanvas مباشرة مش بـWidget: الرسم ده بيشتغل من غير شجرة واجهة،
/// فبيتقدر يتاخد منه صورة في اختبار عادي بدون جهاز، والناتج ثابت.
class VerseImageRenderer {
  const VerseImageRenderer({
    this.width = 1080,
    this.height = 1350,
    this.palette,
  });

  final int width;
  final int height;

  /// لوحة الثيم المختار. **كل لون في الصورة منها** — قبل كده كانت الصورة
  /// بباليت غامق ثابت، فمستخدم «ورق المصحف» أو «نيلي» كان بيشارك بوستر
  /// غامق مش شبه تطبيقه، وهي الحاجة الوحيدة اللي بتطلع بره التطبيق.
  final TarteelPalette? palette;

  TarteelPalette get _p => palette ?? TarteelTokens.dark;

  Color get _backgroundTop => _p.surface;
  Color get _backgroundBottom => _p.background;
  Color get _accent => _p.accent;
  Color get _text => _p.text;
  Color get _muted => _p.secondaryText;

  Future<Uint8List> render({
    required QuranVerse verse,
    required String surahName,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = Size(width.toDouble(), height.toDouble());

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[_backgroundTop, _backgroundBottom],
        ).createShader(Offset.zero & size),
    );

    // إطار داخلي رفيع بلون التطبيق.
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = _accent.withValues(alpha: 0.45);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(48, 48, size.width - 96, size.height - 96),
        const Radius.circular(36),
      ),
      border,
    );

    // نجمة ثمانية خفيفة تملأ الفراغ وراء النص بدل ما البطاقة تبقى فاضية.
    _star(
      canvas,
      Offset(size.width / 2, size.height / 2),
      size.width * 0.42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = _accent.withValues(alpha: 0.07),
    );

    // اسم السورة ورقم الآية فوق.
    final header = _painter(
      'سورة $surahName · الآية ${arabicDigits(verse.ayah)}',
      TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 38,
        color: _accent,
        fontWeight: FontWeight.w600,
      ),
      maxWidth: size.width - 240,
    );
    header.paint(canvas, Offset((size.width - header.width) / 2, 132));

    // خط رفيع تحت العنوان يفصل الرأس عن الآية.
    final ruleY = 132 + header.height + 34;
    canvas.drawLine(
      Offset(size.width * 0.32, ruleY),
      Offset(size.width * 0.68, ruleY),
      Paint()
        ..strokeWidth = 2
        ..color = _accent.withValues(alpha: 0.28),
    );

    // نص الآية: بطل البطاقة. بنكبر الخط لأقصى حجم يخلي النص ياخد ٤٠–٥٠٪ من
    // ارتفاع البطاقة (الهدف ٠٫٤٦ مع مساحة للتنفّس)، وبعدين نوسّطه رأسيًا.
    final maxTextWidth = size.width - 200;
    var bodySize = 150.0;
    TextPainter body;
    while (true) {
      body = _painter(
        verse.uthmani,
        TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: bodySize,
          height: 1.55,
          color: _text,
        ),
        maxWidth: maxTextWidth,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
      );
      if (body.height <= size.height * 0.46 || bodySize <= 48) break;
      bodySize -= 4;
    }
    body.paint(
      canvas,
      Offset((size.width - body.width) / 2, (size.height - body.height) / 2),
    );

    // توقيع التطبيق تحت.
    final footer = _painter(
      'ترتيل · القرآن الكريم',
      TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 32,
        color: _muted,
      ),
      maxWidth: size.width - 240,
    );
    footer.paint(
        canvas, Offset((size.width - footer.width) / 2, size.height - 196));

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data == null) throw StateError('تعذّر تحويل البطاقة لصورة');
    return data.buffer.asUint8List();
  }

  /// نجمة ثمانية: مربعين متساويين واحد متدوّر ٤٥°.
  void _star(Canvas canvas, Offset center, double halfSide, Paint paint) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (final angle in <double>[0, math.pi / 4]) {
      canvas.rotate(angle);
      canvas.drawRect(
        Rect.fromCenter(
            center: Offset.zero, width: halfSide * 2, height: halfSide * 2),
        paint,
      );
      canvas.rotate(-angle);
    }
    canvas.restore();
  }

  TextPainter _painter(
    String text,
    TextStyle style, {
    required double maxWidth,
    TextAlign textAlign = TextAlign.center,
    TextDirection textDirection = TextDirection.rtl,
  }) =>
      TextPainter(
        text: TextSpan(text: text, style: style),
        textAlign: textAlign,
        textDirection: textDirection,
        maxLines: 20,
      )..layout(maxWidth: maxWidth);
}

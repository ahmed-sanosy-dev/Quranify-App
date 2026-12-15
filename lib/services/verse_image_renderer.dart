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
  const VerseImageRenderer({this.width = 1080, this.height = 1350});

  final int width;
  final int height;

  static const Color _backgroundTop = Color(0xFF14201F);
  static const Color _backgroundBottom = Color(0xFF0C1413);
  static const Color _accent = Color(0xFF6FBDB3);
  static const Color _text = Color(0xFFEDE6D8);
  static const Color _muted = Color(0xFF8FA6A2);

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
        ..shader = const LinearGradient(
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
    header.paint(canvas, Offset((size.width - header.width) / 2, 140));

    // نص الآية في وسط البطاقة.
    final body = _painter(
      verse.uthmani,
      TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 64,
        height: 1.8,
        color: _text,
      ),
      maxWidth: size.width - 240,
      textAlign: TextAlign.center,
      textDirection: TextDirection.rtl,
    );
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
        canvas, Offset((size.width - footer.width) / 2, size.height - 210));

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data == null) throw StateError('تعذّر تحويل البطاقة لصورة');
    return data.buffer.asUint8List();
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

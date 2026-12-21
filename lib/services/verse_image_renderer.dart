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
///
/// **هندسة الإطار (٢١ ديسمبر ٢٠٢٦):** البطاقة فيها قوس محراب، وكل النص
/// (الآية والترجمة والتوقيع) بيتحسب جوه عمود محتوى مشتق من القوس نفسه:
/// `contentWidth = width - 2 * (archInset + contentPadding)`. قبل كده كان
/// العمود بيتحسب من عرض البطاقة لوحده (`width - 200`)، فحبر الآية كان
/// بيطلع بره القوس ٦٣px من كل ناحية، والترجمة كانت بتفيض أكتر لأن سطرها
/// أطول. العمود بقى **مشتق من القوس**، فالفايض مستحيل بالبناء مش بالضبط
/// اليدوي، و`test/verse_image_arch_test.dart` بيقيس الحبر في الصورة نفسها
/// ويتأكد إنه جوه القوس.
class VerseImageRenderer {
  const VerseImageRenderer({
    this.width = 1080,
    this.height = 1350,
    required this.palette,
  });

  final int width;
  final int height;

  /// لوحة الثيم المختار. **كل لون في الصورة منها** — قبل كده كانت الصورة
  /// بباليت غامق ثابت، فمستخدم «ورق المصحف» أو «نيلي» كان بيشارك بوستر
  /// غامق مش شبه تطبيقه، وهي الحاجة الوحيدة اللي بتطلع بره التطبيق.
  final TarteelPalette palette;

  /// مسافة القوس من حافة البطاقة.
  static const double archInset = 72;

  /// حشو جوه القوس بين حده وبين عمود النص.
  static const double contentPadding = 56;

  /// نصف قطر القوس = نص عرضه، فالقوس بيقفل في نص الارتفاع العلوي.
  static double archRadius(double w) => (w - archInset * 2) / 2;

  /// عرض عمود المحتوى — **المصدر الوحيد** لعرض أي نص في البطاقة.
  static double contentWidth(double w) =>
      w - (archInset + contentPadding) * 2;

  TarteelPalette get _p => palette;

  Color get _backgroundTop => _p.surface;
  Color get _backgroundBottom => _p.background;
  Color get _accent => _p.accent;
  Color get _text => _p.text;
  Color get _muted => _p.secondaryText;

  Future<Uint8List> render({
    required QuranVerse verse,
    required String surahName,
    String? translation,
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

    final column = contentWidth(size.width);
    final verseTop = _chrome(
      canvas,
      size,
      header: 'سورة $surahName · الآية ${arabicDigits(verse.ayah)}',
      column: column,
    );

    // نص الآية: بطل البطاقة.
    //
    // ٢١ ديسمبر ٢٠٢٦ (قياس على البكسل): أول نسخة كانت بتكبّر الآية لـ٤٦٪ من
    // ارتفاع البطاقة وتحطّ الترجمة تحتها **من غير ما تحسب مجموعهم**، ففي
    // أسوأ حالة (الحشر ٥٩:٢٣) الترجمة كانت بتنزل لآخر صف في الصورة (y=1349)
    // وتطلع بره القوس من تحت. دلوقتي بنحسب المساحة المتاحة (بين خط العنوان
    // والتوقيع) وبنصغّر الآية لحد ما **مجموع الآية + الترجمة** يدخل فيها.
    final footerTop = size.height - 176;
    final available = footerTop - verseTop;

    TextPainter? translationPainter;
    final hasTranslation = translation != null && translation.trim().isNotEmpty;

    var bodySize = 150.0;
    var translationSize = 34.0;
    late TextPainter body;
    while (true) {
      body = _painter(
        verse.uthmani,
        TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: bodySize,
          height: 1.55,
          color: _text,
        ),
        maxWidth: column,
        textAlign: TextAlign.center,
        textDirection: TextDirection.rtl,
      );
      translationPainter = hasTranslation
          ? _painter(
              translation.trim(),
              TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: translationSize,
                height: 1.5,
                color: _muted,
              ),
              maxWidth: column,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
            )
          : null;
      final gap = translationPainter == null ? 0.0 : 24.0;
      final total =
          body.height + gap + (translationPainter?.height ?? 0);
      if (total <= available) break;
      // نصغّر الآية الأول، وبعد ما توصل لأصغر حجم نصغّر الترجمة كمان.
      if (bodySize > 48) {
        bodySize -= 4;
      } else if (translationSize > 24) {
        translationSize -= 2;
      } else {
        break; // مفيش مساحة أكتر: بنقف عند أصغر حجمين.
      }
    }

    final gap = translationPainter == null ? 0.0 : 24.0;
    final blockHeight = body.height + gap + (translationPainter?.height ?? 0);
    final freeSpace = available - blockHeight;
    final bodyTop = verseTop + math.max(0.0, freeSpace / 2);
    body.paint(canvas, Offset((size.width - body.width) / 2, bodyTop));
    translationPainter?.paint(
      canvas,
      Offset(
        (size.width - translationPainter.width) / 2,
        bodyTop + body.height + gap,
      ),
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data == null) throw StateError('تعذّر تحويل البطاقة لصورة');
    return data.buffer.asUint8List();
  }

  /// رأس البطاقة وتوقيعها وقوسها ونجمتها — نفس الهيكل لكل إطار.
  ///
  /// بترجّع أول y مسموح لنص المتن. مستخرجة عشان إطار الترجمة (الصورة
  /// التانية في الزوج) يبقى بنفس القوس والرأس بالظبط، مش تصميم تاني.
  double _chrome(
    Canvas canvas,
    Size size, {
    required String header,
    required double column,
  }) {
    final arch = _archRect(size);
    _archPath(arch, size);

    final archPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = _accent.withValues(alpha: 0.45);
    canvas.drawPath(_archPath(arch, size), archPaint);

    _star(
      canvas,
      Offset(size.width / 2, size.height / 2),
      contentWidth(size.width) * 0.30,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = _accent.withValues(alpha: 0.07),
    );

    final head = _painter(
      header,
      TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 38,
        color: _accent,
        fontWeight: FontWeight.w600,
      ),
      maxWidth: column,
    );
    final headerTop = arch.top + archRadius(size.width) * 0.52;
    head.paint(canvas, Offset((size.width - head.width) / 2, headerTop));

    final ruleY = headerTop + head.height + 26;
    canvas.drawLine(
      Offset(size.width * 0.36, ruleY),
      Offset(size.width * 0.64, ruleY),
      Paint()
        ..strokeWidth = 2
        ..color = _accent.withValues(alpha: 0.28),
    );

    final footer = _painter(
      'ترتيل · القرآن الكريم',
      TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 32,
        color: _muted,
      ),
      maxWidth: column,
    );
    footer.paint(
        canvas, Offset((size.width - footer.width) / 2, size.height - 152));

    return ruleY + 40;
  }

  /// هل الآية + الترجمة يدخلوا إطار واحد **بحجم مقروء**؟
  ///
  /// الحدود الدنيا: ٩٦ للآية و٢٨ للترجمة. تحت كده بنقف — التصغير لحد ما
  /// يدخل بيخلّي الخط مش مقروء، وده اللي البنّاء رفضه.
  bool _fitsOneFrame(QuranVerse verse, String notes) {
    final size = Size(width.toDouble(), height.toDouble());
    final column = contentWidth(size.width);
    final arch = _archRect(size);
    final header = _painter(
      'سورة · الآية ${arabicDigits(verse.ayah)}',
      const TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 38,
        fontWeight: FontWeight.w600,
      ),
      maxWidth: column,
    );
    final verseTop =
        arch.top + archRadius(size.width) * 0.52 + header.height + 26 + 40;
    final available = (size.height - 176) - verseTop;
    final body = _painter(
      verse.uthmani,
      const TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 96,
        height: 1.55,
      ),
      maxWidth: column,
    );
    final note = _painter(
      notes,
      const TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 28,
        height: 1.5,
      ),
      maxWidth: column,
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    );
    return body.height + 24 + note.height <= available;
  }

  /// إطار الترجمة لوحدها: نفس القوس والرأس، متن الترجمة في النص.
  Future<Uint8List> _renderNotes({
    required String notes,
    required String surahName,
    required int ayah,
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
    final column = contentWidth(size.width);
    final top = _chrome(
      canvas,
      size,
      header: 'سورة $surahName · الآية ${arabicDigits(ayah)} · الترجمة',
      column: column,
    );
    final available = (size.height - 176) - top;

    var fontSize = 40.0;
    late TextPainter body;
    while (true) {
      body = _painter(
        notes,
        TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: fontSize,
          height: 1.55,
          color: _text,
        ),
        maxWidth: column,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      );
      if (body.height <= available || fontSize <= 22) break;
      fontSize -= 2;
    }
    final bodyTop = top + math.max(0.0, (available - body.height) / 2);
    body.paint(canvas, Offset((size.width - body.width) / 2, bodyTop));

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    picture.dispose();
    if (data == null) throw StateError('تعذّر تحويل البطاقة لصورة');
    return data.buffer.asUint8List();
  }

  /// إطارات المشاركة: إطار واحد، أو **زوج** لما الآية + الترجمة ما يدخلوش
  /// إطار واحد بحجم مقروء (الحشر ٥٩:٢٣: ٢٨٣ حرف آية + ٧٧٧ حرف ترجمة).
  ///
  /// الإطار الأول الآية، والتاني الترجمة — الاتنين منتج نهائي، مش نسخة من
  /// بعض. قبل كده كان التصغير بيوصّل لحد ٤٨px عشان يدخلوا، وده اللي خلى
  /// الخط مش مقروء؛ والقرار هنا بالمساحة مش بالتصغير.
  Future<List<Uint8List>> renderFrames({
    required QuranVerse verse,
    required String surahName,
    String? translation,
  }) async {
    final notes =
        (translation != null && translation.trim().isNotEmpty)
            ? translation.trim()
            : null;
    if (notes == null) {
      return <Uint8List>[await render(verse: verse, surahName: surahName)];
    }
    if (_fitsOneFrame(verse, notes)) {
      return <Uint8List>[
        await render(verse: verse, surahName: surahName, translation: notes),
      ];
    }
    return <Uint8List>[
      await render(verse: verse, surahName: surahName),
      await _renderNotes(notes: notes, surahName: surahName, ayah: verse.ayah),
    ];
  }

  /// مستطيل القوس: من `archInset` لكل حافة، والقمة نصف دايرة.
  Rect _archRect(Size size) => Rect.fromLTRB(
        archInset,
        archInset,
        size.width - archInset,
        size.height - archInset,
      );

  /// مسار المحراب: جوانب مستقيمة وقمة نصف دايرة.
  Path _archPath(Rect rect, Size size) {
    final radius = rect.width / 2;
    return Path()
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.top + radius)
      ..arcToPoint(
        Offset(rect.right, rect.top + radius),
        radius: Radius.circular(radius),
        clockwise: true,
      )
      ..lineTo(rect.right, rect.bottom)
      ..close();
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

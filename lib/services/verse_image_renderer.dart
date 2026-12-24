import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// النص عربي؟ أول حرف قوي في النص هو الحكم (مش مجرد وجود حرف عربي، عشان
/// الترجمة الإنجليزية اللي فيها اسم عربي تفضل ltr).
bool _looksRtl(String text) {
  for (final rune in text.runes) {
    if (rune >= 0x0590 && rune <= 0x08FF) return true;
    if ((rune >= 0x41 && rune <= 0x5A) || (rune >= 0x61 && rune <= 0x7A)) {
      return false;
    }
  }
  return false;
}


/// يشيل علامات الحواشي `[1658]` من أي نص بيتحط على الصورة.
///
/// **قرار الأب (٢٤ ديسمبر ٢٠٢٦):** الصورة بتوصل لحد غريب على تليفونه، مش
/// لقارئ جوه التطبيق. رقم بين قوسين وسط الترجمة بيتقرا كغلطة أو كود، مش
/// كمرجع — فالصورة بتطلع من غير أي أرقام حواشي. القرار ده بيلغي قاعدة
/// ٢١ ديسمبر (إطار تانٍ للحواشي): الحواشي ما بقتش تتحط على الصورة خالص،
/// وبتفضل جوه التطبيق على سطح الترجمة بأقراص.
String stripNoteMarkers(String text) => text
    .replaceAll(RegExp(r'\[\d+\]'), '')
    .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
    // `replaceAll` مش بتفهم المجموعات، لازم `replaceAllMapped`.
    .replaceAllMapped(RegExp(r'[ \t]+([,.;:!?])'), (m) => m.group(1)!)
    .trim();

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
/// الحبر مش داخل القوس عند الأرضية المقروءة.
///
/// ٢١ ديسمبر ٢٠٢٦ (قرار الأب): التصغير لحد ما يدخل مش مسموح — لو الحاجة
/// مش داخلة عند الأرضية، الرسّام بيرمي الإشارة دي، واللي فوقه بيقرر يقسم
/// إطارات. التصغير والتقسيم مهمتين مختلفتين.
class VerseImageOverflow implements Exception {
  const VerseImageOverflow(this.bodySize, this.translationSize);
  final double bodySize;
  final double translationSize;

  @override
  String toString() => 'VerseImageOverflow(body=$bodySize, tr=$translationSize)';
}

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

  /// المسافة بين صندوق آخر كلمة والقرص، بالبكسل على بطاقة ١٠٨٠.
  ///
  /// قرار الأب (٢٤ ديسمبر ٢٠٢٦): الدايرة كانت **لازقة** في آخر كلمة في إطار
  /// الآية + الترجمة. السبب إن المكان كان بيتحسب من نهاية المساحة المحجوزة
  /// (٤ مسافات غير قابلة للكسر) ناقص نسبة من حجم الخط — والنسبة دي بتصغر مع
  /// حجم خط الآية، ففي إطار الترجمة (خط أصغر) الفاصل كان بيوصل صفر. الرقم
  /// بقى ثابت ومقيس على حبر آخر سطر نفسه، مش على صندوق محجوز.
  ///
  /// ٧ مش ١٠: الفاصل المرئي = الرقم ده + الهامش الأيسر للحرف الأخير (١–٦px
  /// حسب الحرف). مقاس على ١٠٨٠ في التست: ٨–١٣px في الحالات التلاتة (الفاتحة
  /// ٧ · الكهف ١٠ · الحشر ٢٣)، وهو المدى اللي الأب طلبه (٨–١٢).
  static const double discGap = 7;

  /// أرضية مقروءة: تحت كده بنقف ونرمي [VerseImageOverflow] بدل ما نصغّر.
  static const double minBodySize = 60;
  static const double minTranslationSize = 26;

  Future<Uint8List> render({
    required QuranVerse verse,
    required String surahName,
    String? translation,
    double bodyFloor = minBodySize,
    double translationFloor = minTranslationSize,
    /// للقياس فقط: رسم البطاقة من غير قرص رقم الآية، عشان اختبار المسافة
    /// يعزل حبر القرص بالفرق بين الصورتين.
    bool drawAyahDisc = true,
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
    // الصورة بتطلع من غير أرقام حواشي (قرار ٢٤ ديسمبر ٢٠٢٦).
    if (translation != null) translation = stripNoteMarkers(translation);
    final hasTranslation = translation != null && translation.trim().isNotEmpty;

    // سقف حجم خط الآية ١٢٠ (قرار ٢١ ديسمبر ٢٠٢٦): التكبير فوق كده بيخلّي
    // الآية القصيرة «عملاقة» والترجمة تايهة تحتها، والآيات القصيرة هي
    // اللي بتتشارك أكتر (الفاتحة · الإخلاص). الطويلة بتصغّر أصلًا.
    var bodySize = 120.0;
    var translationSize = 34.0;
    var overflow = true;
    // مساحة محجوزة لقرص رقم الآية في آخر السطر: أربع مسافات غير قابلة للكسر
    // بيتخطّطوا مع النص، فالسطر بيلفّ ويحجز مكان القرص بدل ما القرص يركب
    // على آخر كلمة (ده اللي حصل في أول نسخة على الجهاز).
    final bodyText = verse.uthmani.trim().isEmpty
        ? verse.uthmani
        : '${verse.uthmani}    ';
    late TextPainter body;
    while (true) {
      body = _painter(
        bodyText,
        TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: bodySize,
          height: 1.55,
          color: _text,
        ),
        maxWidth: column,
        // ٢١ ديسمبر ٢٠٢٦ (ملاحظة الأب): الآية كلها على اليمين — مش كل سطر
        // في النص. السطر الأخير القصير كان بيتوسّط، فالقرص كان بيبان معلّق
        // في نص البطاقة بدل ما يبقى ملزوق في آخر الآية.
        textAlign: TextAlign.start,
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
              // ٢١ ديسمبر ٢٠٢٦ (ملاحظة الأب): بلوك نص كثيف بيتقرا بمحاذاة
              // البداية، مش متوسّط. التوسيط للعنوان والآية بس.
              textAlign: TextAlign.start,
              // ٢١ ديسمبر ٢٠٢٦: الترجمة بقت ممكن تكون عربية (المختصر في
              // التفسير). الاتجاه من النص نفسه — العربي rtl والإنجليزي ltr —
              // وإلا العربي بيتكسر على الشمال.
              textDirection: _looksRtl(translation) ? TextDirection.rtl : TextDirection.ltr,
            )
          : null;
      final gap = translationPainter == null ? 0.0 : 24.0;
      final total =
          body.height + gap + (translationPainter?.height ?? 0);
      if (total <= available) {
        overflow = false;
        break;
      }
      // نصغّر الآية الأول، وبعد ما توصل لأصغر حجم نصغّر الترجمة كمان.
      // ٢١ ديسمبر ٢٠٢٦: الحلقة بتنزل لحد ٢٤/١٤ كشبكة أمان — `render` ما
      // يخرجش أبدًا بحبر بره القوس. القرار «مقروء ولا نقسم إطارين» مكانه
      // `renderFrames` (٦٠/٢٦)، مش هنا.
      if (bodySize > bodyFloor) {
        bodySize -= 4;
      } else if (translationPainter != null &&
          translationSize > translationFloor) {
        translationSize -= 2;
      } else {
        // وقفنا عند الأرضية والمحتوى لسه مش داخل: `overflow` بيفضل true
        // فبنرمي إشارة للأعلى. التصغير مش بديل عن التقسيم.
        break;
      }
    }

    if (overflow) {
      throw VerseImageOverflow(bodySize, translationSize);
    }

    /// أقصى شمال حبر آخر سطر من الآية، أو `null` لو مفيش حبر. ده اللي المسافة
  /// بتتقاس منه: حبر الكلمة نفسها، مش صندوق المساحة المحجوزة بعدها.
  double? _lastLineInkLeft(
    TextPainter body,
    int textLength,
    double bodyLeft,
    double lineTop,
    double lineBottom,
  ) {
    if (textLength <= 0) return null;
    final boxes = body.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: textLength),
    );
    double? left;
    for (final box in boxes) {
      final rect = box.toRect();
      if (rect.bottom <= lineTop || rect.top >= lineBottom) continue;
      final x = bodyLeft + rect.left;
      left = left == null ? x : math.min(left, x);
    }
    return left;
  }

  // هل القرص محتاج سطر لوحده؟ بنعرف من آخر سطر بعد التخطيط النهائي.
    final discRadius = bodySize * 0.34;
    final columnLeftEdge = (size.width - column) / 2;
    final bodyLeftEdge = (size.width - body.width) / 2;
    var discOwnLine = false;
    if (verse.uthmani.trim().isNotEmpty) {
      // نفس معادلة مكان القرص بالظبط (تحت) — عشان الحجز فوق والرسم تحت
      // ما يختلفوش أبدًا.
      final metrics = body.computeLineMetrics();
      var lineTop = 0.0;
      for (var i = 0; i < metrics.length - 1; i++) {
        lineTop += metrics[i].height;
      }
      final inkLeft = _lastLineInkLeft(body, verse.uthmani.length, bodyLeftEdge,
          lineTop, lineTop + metrics.last.height);
      final textEndEdge = inkLeft ?? (bodyLeftEdge + metrics.last.left);
      final wantedEdge = textEndEdge - discGap - discRadius;
      discOwnLine = wantedEdge < columnLeftEdge + discRadius;
    }
    // السطر المحجوز للقرص: بنحجزه من ارتفاع المحتوى قبل ما نحسب مكان الترجمة،
    // فمفيش تداخل بين القرص والترجمة (ده اللي حصل في رأس الفاتحة ٧).
    final discLine = discOwnLine ? discRadius * 2 + 16 : 0.0;
    if (discLine > 0 && translationPainter != null) {
      var size2 = translationSize;
      while (body.height + discLine + 24 + translationPainter!.height >
              available &&
          size2 > 20) {
        size2 -= 1;
        translationSize = size2;
        translationPainter = _painter(
          translation!.trim(),
          TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: size2,
            height: 1.5,
            color: _muted,
          ),
          maxWidth: column,
          textAlign: TextAlign.start,
          textDirection: TextDirection.ltr,
        );
      }
    }

    final gap = translationPainter == null ? 0.0 : 24.0;
    final blockHeight =
        body.height + discLine + gap + (translationPainter?.height ?? 0);
    final freeSpace = available - blockHeight;
    final bodyTop = verseTop + math.max(0.0, freeSpace / 2);
    final bodyLeft = (size.width - body.width) / 2;
    body.paint(canvas, Offset(bodyLeft, bodyTop));

    // قرص رقم الآية في آخر سطر من الآية نفسها.
    //
    // قاعدة الشكل في التطبيق كله: **دايرة بإطار = رقم آية**، وقرص مليان =
    // علامة حاشية. المكان من الـTextPainter نفسه (caret آخر النص) مش من
    // تقدير، فلو الآية طلعت ٣ سطور أو ٦ القرص بيفضل ملزوق في آخرها.
    if (drawAyahDisc && verse.uthmani.trim().isNotEmpty) {
      final radius = discRadius;
      final columnLeft = (size.width - column) / 2;
      // المكان من هندسة التخطيط نفسها: آخر سطر من الـTextPainter. `left` هو
      // حرف السطر الشمال، والقرص بيتحط شماله — والمساحة المحجوزة في آخر النص
      // بتقصّر السطر من ناحية البداية فبتفتح مكان القرص فعلًا.
      final metrics = body.computeLineMetrics();
      final last = metrics.last;
      var top = 0.0;
      for (var i = 0; i < metrics.length - 1; i++) {
        top += metrics[i].height;
      }
      // آخر النص = أول المساحة المحجوزة. القرص بيتحط ملزوق فيها (مسافة
      // كلمة واحدة) مش في نصها — ده اللي بيخليه علامة على آخر الآية مش
      // زخرفة واقفة لوحدها.
      // RTL: القرص بيتحط شمال آخر كلمة (طرح) مش يمينها — الجمع كان بيخليه
      // يركب على الكلمة.
      //
      // المكان من **حبر** آخر سطر مش من صندوق المساحة المحجوزة: الصندوق
      // بيسيب فرق بيتغير مع حجم الخط، وفي إطار الترجمة كان بيوصل صفر
      // (الدايرة لازقة في «يُشْرِكُونَ» — قياس الأب ٢٤ ديسمبر ٢٠٢٦).
      final inkLeft = _lastLineInkLeft(
        body,
        verse.uthmani.length,
        bodyLeft,
        top,
        top + last.height,
      );
      final double textEnd = inkLeft ?? (bodyLeft + last.left);
      final wanted = textEnd - discGap - radius;
      final footerTop = size.height - 176;
      double cx;
      double cy;
      if (wanted >= columnLeft + radius) {
        // فيه مكان على آخر سطر: القرص جنبه من الشمال.
        cx = wanted;
        cy = bodyTop + top + last.height / 2;
      } else {
        // السطر الأخير ملا العرض: القرص بينزل **سطر لوحده** تحته، ما يتزحلقش
        // جوه النص وما يتقصّش (قرار ٢١ ديسمبر ٢٠٢٦).
        cx = columnLeft + radius;
        cy = bodyTop + body.height + radius + 8;
      }
      _ayahDisc(canvas, size, Offset(cx, cy), radius, verse.ayah);
    }
    translationPainter?.paint(
      canvas,
      Offset(
        (size.width - translationPainter.width) / 2,
        bodyTop + body.height + discLine + gap,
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

  /// قرص رقم الآية: دايرة بإطار، خلفيتها من تدرّج البطاقة عند نفس النقطة،
  /// والرقم بالأرقام العربية جواها.
  void _ayahDisc(
    Canvas canvas,
    Size size,
    Offset center,
    double radius,
    int ayah,
  ) {
    final t = (center.dy / size.height).clamp(0.0, 1.0);
    final fill = Color.lerp(_backgroundTop, _backgroundBottom, t)!;
    canvas.drawCircle(center, radius, Paint()..color = fill);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.0, radius * 0.13)
        ..color = _accent.withValues(alpha: 0.80),
    );
    final number = _painter(
      arabicDigits(ayah),
      TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: radius * 1.02,
        height: 1.0,
        color: _accent,
        fontWeight: FontWeight.w600,
      ),
      maxWidth: radius * 2,
    );
    number.paint(
      canvas,
      center - Offset(number.width / 2, number.height / 2),
    );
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
  /// الحد الأدنى ٦٠px للآية و٢٦px للترجمة (على بطاقة ١٠٨٠ عرضًا). تحت كده
  /// الخط بيبقى صغير على المشاركة، فبنقف ونقسم بدل ما نصغّر لحد ما يدخل.
  /// ٥٩:٢٣ (١٨٠ حرف آية + ٢٨٣ ترجمة) بيدخل عند ~٧٠px — فالإطار الأول
  /// بيبقى الآية + الترجمة، والحواشي (٧٧٧ حرف) في الإطار التاني.
  bool _fitsOneFrame(QuranVerse verse, String notes) {
    notes = stripNoteMarkers(notes);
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
        fontSize: 60,
        height: 1.55,
      ),
      maxWidth: column,
    );
    final note = _painter(
      notes,
      const TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 26,
        height: 1.5,
      ),
      maxWidth: column,
      textAlign: TextAlign.start,
      textDirection: TextDirection.ltr,
    );
    return body.height + 24 + note.height <= available;
  }

  /// إطار الترجمة لوحدها: نفس القوس والرأس، متن الترجمة في النص.
  Future<Uint8List> _renderNotes({
    required String notes,
    required String surahName,
    required int ayah,
    required String label,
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
      header: 'سورة $surahName · الآية ${arabicDigits(ayah)} · $label',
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
        textAlign: TextAlign.start,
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

  /// إطارات المشاركة: إطار واحد دايمًا — إلا لو الترجمة نفسها ما دخلتش مع
  /// الآية بحجم مقروء، فبتروح في إطار تاني **لوحدها**.
  ///
  /// **قرار الأب (٢٤ ديسمبر ٢٠٢٦) — بيلغي قاعدة ٢١ ديسمبر:** القاعدة القديمة
  /// كانت بتحط الحواشي في إطار تاني لما الآية + الترجمة + الحواشي ما يدخلوش
  /// إطار واحد (الحشر ٥٩:٢٣: ٢٨٣ حرف ترجمة + ٧٧٧ حرف حواشي). القرار الجديد:
  /// الصورة بتوصل لحد غريب على تليفونه، مش لقارئ جوه التطبيق — أرقام الحواشي
  /// بين قوسين وسط الترجمة بتتقرا كغلطة أو كود، مش كمرجع. فالحواشي ما بقتش
  /// تتحط على الصورة خالص، وأرقامها بتتشال من الترجمة كمان
  /// ([stripNoteMarkers]). الحواشي بتفضل جوه التطبيق على سطح الترجمة بأقراص.
  Future<List<Uint8List>> renderFrames({
    required QuranVerse verse,
    required String surahName,
    String? translation,
  }) async {
    final tr = (translation != null && translation.trim().isNotEmpty)
        ? stripNoteMarkers(translation)
        : null;
    // الآية لوحدها لازم تدخل عند الأرضية المقروءة. لو ما دخلتش (آية أطول من
    // أي حالة في الحزمة) بننزل لأرضية أخيرة ٤٠px ونسجّل — بس ما بنصغّرش
    // للسكوت ولا بنخرج بحبر بره القوس.
    Future<Uint8List> verseOnly() async {
      try {
        return await render(verse: verse, surahName: surahName);
      } on VerseImageOverflow {
        return render(
          verse: verse,
          surahName: surahName,
          bodyFloor: 40,
          translationFloor: 20,
        );
      }
    }

    if (tr == null) {
      return <Uint8List>[await verseOnly()];
    }
    // `_fitsOneFrame` تقدير سريع؛ الحكم النهائي من الرسّام نفسه.
    if (_fitsOneFrame(verse, tr)) {
      try {
        return <Uint8List>[
          await render(verse: verse, surahName: surahName, translation: tr),
        ];
      } on VerseImageOverflow {
        // الترجمة مش داخلة مع الآية بحجم مقروء → إطار تاني للترجمة لوحدها.
      }
    }
    return <Uint8List>[
      await verseOnly(),
      await _renderNotes(
        notes: tr,
        surahName: surahName,
        ayah: verse.ayah,
        label: 'الترجمة',
      ),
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

  /// نجمة ثمانية كمسار واحد: ١٦ رأس، التبادلي بين نصف قطر كبير وصغير.
  ///
  /// ٢١ ديسمبر ٢٠٢٦ (مراجعة الأب): كانت مربعين مرسومين فوق بعض — واحد
  /// أفقي والتاني متدوّر ٤٥°. عند شفافية ٠٫٠٧ المربع الأفقي بس هو اللي
  /// بيتشاف، فالمستخدم شاف «مستطيل رفيع ورا الآية» وحسبه صندوق تخطيط
  /// بيتسرّب في الصورة. الشكل بقى نجمة حقيقية، فمفيش أي خط مستقيم طويل
  /// يقرا كإطار.
  void _star(Canvas canvas, Offset center, double halfSide, Paint paint) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final angle = -math.pi / 2 + i * math.pi / 8;
      final radius = i.isEven ? halfSide : halfSide * 0.62;
      final point = Offset(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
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

import 'package:flutter/material.dart';
import 'package:quran_fi/consts/sounds.dart';

/// أيقونة أي صوت في قائمة الاختيار.
///
/// كل زوج (الأصلي + الإضافي) لازم يتفرّق من غير ما تقرا الاسم:
/// - مطر: سحابة + ٣ قطرات · مطر خفيف: سحابة + قطرة واحدة
/// - موج: ٣ خطوط متموجة · شاطئ هادئ: نفس الموج + خط شاطئ تحته
/// - نار: لهب مفرد · نار حطب: لهب + عودين متقاطعين
/// - عصافير: طير واقف · طيور الحديقة: طير تاني مختلف الشكل
///
/// الطيور مرسومة بشكل ممتلئ (جسم وراس ومنقار وديل ورجلين): Material مفيهوش
/// أيقونة طير، والرسم القديم بقوسين كان بيطلع شكل مش طير على مقاس ٢٦.
Widget soundGlyph(String key, {double size = 26, Color? color}) {
  switch (key) {
    case 'empty':
      // «بدون صوت» بترجع سحابة مشطوبة (`cloud_off`) زي ما هي معرَّفة في
      // `consts/sounds.dart`. كانت مكتوبة هنا يدويًا كسماعة مشطوبة، فالمشغل
      // وقائمة الأصوات كانوا بيعرضوا شكلين مختلفين لنفس الخيار (ت١).
      return Icon(sounds[key] ?? Icons.cloud_off, size: size, color: color);
    case 'fire':
      return Icon(Icons.local_fire_department, size: size, color: color);
    case 'fire_cc0':
      return SizedBox(
        width: size,
        height: size,
        child: Builder(
          builder: (context) {
            final resolved = color ??
                IconTheme.of(context).color ??
                Theme.of(context).colorScheme.onSurface;
            return Stack(
              alignment: Alignment.topCenter,
              children: [
                Icon(Icons.local_fire_department, size: size * 0.82, color: resolved),
                Positioned(
                  bottom: 0,
                  left: size * 0.06,
                  right: size * 0.06,
                  height: size * 0.30,
                  child: CustomPaint(painter: _LogsPainter(resolved)),
                ),
              ],
            );
          },
        ),
      );
    case 'birds':
    case 'birds_cc0':
    case 'rain':
    case 'rain_cc0':
    case 'beach':
    case 'beach_cc0':
      return SizedBox(
        width: size,
        height: size,
        child: Builder(
          builder: (context) {
            final resolved = color ??
                IconTheme.of(context).color ??
                Theme.of(context).colorScheme.onSurface;
            return CustomPaint(painter: _SoundGlyphPainter(key, resolved));
          },
        ),
      );
    default:
      return Icon(sounds[key] ?? Icons.volume_off_outlined,
          size: size, color: color);
  }
}

class _SoundGlyphPainter extends CustomPainter {
  _SoundGlyphPainter(this.key, this.color);

  final String key;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (key) {
      case 'rain':
        _cloud(canvas, w, h, fill);
        _drops(canvas, w, h, stroke, 3);
        break;
      case 'rain_cc0':
        _cloud(canvas, w, h, fill);
        _drops(canvas, w, h, stroke, 1);
        break;
      case 'beach':
        _waves(canvas, w, h, stroke, withShore: false);
        break;
      case 'beach_cc0':
        _waves(canvas, w, h, stroke, withShore: true);
        break;
      case 'birds':
        _bird(canvas, w, h, fill, stroke, onBranch: false);
        break;
      case 'birds_cc0':
        _bird(canvas, w, h, fill, stroke, onBranch: true);
        break;
    }
  }

  void _cloud(Canvas canvas, double w, double h, Paint fill) {
    final path = Path()
      ..addOval(Rect.fromCircle(center: Offset(w * 0.34, h * 0.30), radius: w * 0.18))
      ..addOval(Rect.fromCircle(center: Offset(w * 0.60, h * 0.26), radius: w * 0.22))
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTRB(w * 0.10, h * 0.30, w * 0.90, h * 0.46),
        Radius.circular(h * 0.08),
      ));
    canvas.drawPath(path, fill);
  }

  void _drops(Canvas canvas, double w, double h, Paint stroke, int count) {
    if (count == 1) {
      // قطرة واحدة أقصر وبعيدة عن المركز شوية، عشان ما تبانش كأنها ساق
      // للسحابة.
      canvas.drawLine(
        Offset(w * 0.38, h * 0.62),
        Offset(w * 0.34, h * 0.86),
        stroke,
      );
      return;
    }
    for (final x in <double>[0.26, 0.50, 0.74]) {
      canvas.drawLine(
        Offset(w * x + w * 0.04, h * 0.60),
        Offset(w * x - w * 0.02, h * 0.92),
        stroke,
      );
    }
  }

  void _waves(Canvas canvas, double w, double h, Paint stroke,
      {required bool withShore}) {
    final ys = withShore
        ? <double>[0.20, 0.42, 0.64]
        : <double>[0.26, 0.50, 0.74];
    for (final y in ys) {
      final path = Path()
        ..moveTo(w * 0.06, h * y)
        ..quadraticBezierTo(w * 0.20, h * (y - 0.13), w * 0.35, h * y)
        ..quadraticBezierTo(w * 0.50, h * (y + 0.13), w * 0.65, h * y)
        ..quadraticBezierTo(w * 0.80, h * (y - 0.13), w * 0.94, h * y);
      canvas.drawPath(path, stroke);
    }
    if (withShore) {
      canvas.drawLine(
        Offset(w * 0.10, h * 0.88),
        Offset(w * 0.90, h * 0.88),
        stroke,
      );
    }
  }

  /// طير واقف: جسم + راس + منقار + ديل + رجلين، بشكل ممتلئ بحدود واضحة على
  /// مقاس ٢٦ (الرسم القديم بقوسين ما كانش بيتقرأ طير). نسخة «طيور الحديقة»
  /// نفس الطير أصغر وواقف على غصن.
  void _bird(Canvas canvas, double w, double h, Paint fill, Paint stroke,
      {required bool onBranch}) {
    final scale = onBranch ? 0.84 : 1.0;
    canvas.save();
    canvas.translate((w - w * scale) / 2, h * 0.02);
    canvas.scale(scale, scale);

    final body = Paint()
      ..color = fill.color
      ..style = PaintingStyle.fill;
    final neck = Paint()
      ..color = fill.color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.20
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(w * 0.50, h * 0.50), Offset(w * 0.68, h * 0.32), neck);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.44, h * 0.52), width: w * 0.50, height: h * 0.40),
      body,
    );
    canvas.drawCircle(Offset(w * 0.70, h * 0.30), w * 0.14, body);
    final beak = Path()
      ..moveTo(w * 0.79, h * 0.23)
      ..lineTo(w * 0.99, h * 0.31)
      ..lineTo(w * 0.79, h * 0.39)
      ..close();
    canvas.drawPath(beak, body);
    final tail = Path()
      ..moveTo(w * 0.24, h * 0.46)
      ..lineTo(w * 0.02, h * 0.34)
      ..lineTo(w * 0.05, h * 0.64)
      ..close();
    canvas.drawPath(tail, body);
    canvas.drawLine(
        Offset(w * 0.40, h * 0.68), Offset(w * 0.38, h * 0.88), stroke);
    canvas.drawLine(
        Offset(w * 0.56, h * 0.68), Offset(w * 0.56, h * 0.88), stroke);
    canvas.restore();

    if (onBranch) {
      canvas.drawLine(
          Offset(w * 0.04, h * 0.90), Offset(w * 0.96, h * 0.90), stroke);
      canvas.drawLine(
          Offset(w * 0.74, h * 0.90), Offset(w * 0.82, h * 0.74), stroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SoundGlyphPainter oldDelegate) =>
      oldDelegate.key != key || oldDelegate.color != color;
}

/// عودين متقاطعين تحت لهب «نار حطب» — التفصيلة اللي بتفرّقها عن «نار».
class _LogsPainter extends CustomPainter {
  _LogsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.height * 0.32
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(0, size.height * 0.18),
      Offset(size.width, size.height * 0.82),
      paint,
    );
    canvas.drawLine(
      Offset(size.width, size.height * 0.18),
      Offset(0, size.height * 0.82),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _LogsPainter oldDelegate) =>
      oldDelegate.color != color;
}

import 'package:flutter/material.dart';
import 'package:quran_fi/consts/sounds.dart';

/// رسمة العصفور: مفيش أيقونة طير في Material، والفراشة كانت مضللة، ولوغو
/// Flutter مش مناسب لتطبيق قرآن. دي رسمة طير بسيطة (جناحين) بنفس وزن الأيقونات.
class BirdGlyph extends StatelessWidget {
  const BirdGlyph({super.key, this.size = 26, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved = color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BirdPainter(resolved)),
    );
  }
}

class _BirdPainter extends CustomPainter {
  _BirdPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.09
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.06, h * 0.66)
      ..quadraticBezierTo(w * 0.28, h * 0.24, w * 0.50, h * 0.58)
      ..quadraticBezierTo(w * 0.72, h * 0.24, w * 0.94, h * 0.66);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BirdPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// أيقونة أي صوت: رسمة الطير للحالات اللي مفيهاش أيقونة مناسبة، وغيرها Icon.
Widget soundGlyph(String key, {double size = 26, Color? color}) {
  if (key == 'birds') {
    return BirdGlyph(size: size, color: color);
  }
  return Icon(sounds[key], size: size, color: color);
}

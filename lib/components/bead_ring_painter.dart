import 'dart:math' as math;

import 'package:flutter/material.dart';

/// يرسم السبحة: خيط دائري وخرز له مادة (تدرّج شعاعي، لمعة، ظل داخلي،
/// ظل خارجي)، وخرزة إمام أكبر عند نقطة البداية، وإضاءة واحدة لكل الخرز من
/// أعلى اليسار. الاتجاه RTL: الخرز يتقدّم للشمال مع كل لمسة.
class BeadRingPainter extends CustomPainter {
  BeadRingPainter({
    required this.total,
    required this.count,
    required this.accent,
    required this.dim,
    required this.onAccent,
    this.pop = 1,
    this.inset = 20,
    this.beadDiameter,
  });

  final int total;
  final int count;
  final Color accent;
  final Color dim;
  final Color onAccent;

  /// نبض الخرزة الحالية ٠..١ (اللمسة).
  final double pop;

  /// المسافة من الحرف للدايرة — الخرز بيقعد على نصف القطر ده.
  final double inset;

  /// قطر الحبّة. `null` = القاعدة التلقائية اللي بتتكيّف مع العدد.
  final double? beadDiameter;

  /// **قاعدة القطر، في مكان واحد وقابلة للقياس.**
  ///
  /// الحبّة بتاخد ٧٨٪ من المسافة بين حبّتين، بين حد أدنى ٢dp (عشان تفضل
  /// حبّة مش خيط) وحد أقصى ١٢dp (عشان ٣٣ حبّة ما يبقوش كرات).
  static double beadDiameterFor({required double radius, required int total}) {
    if (total <= 0) return 0;
    final double spacing = 2 * math.pi * radius / total;
    // الحد الأدنى ٤٫٥dp: تحته الحبّة بتبقى نقطة مش حبّة.
    return (spacing * 0.78).clamp(4.5, 12.0);
  }

  /// **حد التحوّل: لحد ٩٩ حبّة، وفوق كده قوس.**
  ///
  /// ٩٩٩ حبّة على دايرة ٢٠٠dp = ٠٫٥٩dp للحبّة — مستحيل تبان حبّات. بدل ما
  /// نكدب على المستخدم بحبّات متداخلة، الشكل بيتغيّر بصراحة عند ١٠٠.
  static bool usesBeads(int target) => target <= 99;

  /// قاعدة الحجم القديمة (اللي في `tasbih_page`): ثابتة على ٣ مستويات.
  /// سايبها للشاشة القديمة عشان اللي في إيد المستخدم ما يتغيّرش تحته،
  /// والشاشة الجديدة بتاخد القاعدة التلقائية اللي بتتكيّف مع العدد.
  static double legacyBeadDiameter(int total) =>
      total > 60 ? 4.4 : (total > 40 ? 5.6 : 8.0);

  /// عدد الحبّات اللي بتترسم = الهدف. الاختبار بيثبّت ده.
  int get beadCount => total;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - inset;
    final baseBead = beadDiameter ??
        BeadRingPainter.beadDiameterFor(radius: radius, total: total);
    final currentIndex = count >= total ? total - 1 : count;

    canvas.drawCircle(
      center.translate(0, 8),
      radius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = dim.withValues(alpha: 0.85),
    );

    for (var i = 0; i < total; i++) {
      final angle = -math.pi / 2 - (2 * math.pi * i / total);
      final pos =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      final isDone = i < count;
      final isCurrent = i == currentIndex;
      final isImam = i == 0;
      final popT = pop.clamp(0.0, 1.0);
      final scale = isCurrent ? 1 + 0.45 * popT : 1.0;
      final r = baseBead * (isImam ? 1.35 : 1.0) * scale;
      final base = isDone || isCurrent ? accent : dim;
      final light =
          Color.lerp(base, Colors.white, isDone || isCurrent ? 0.55 : 0.35)!;
      final dark = Color.lerp(base, Colors.black, 0.45)!;

      canvas.drawCircle(
        pos.translate(0.9, 1.8),
        r,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.45),
      );

      final rect = Rect.fromCircle(center: pos, radius: r);
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.45, -0.5),
            radius: 1.15,
            colors: <Color>[light, base, dark],
            stops: const <double>[0.0, 0.55, 1.0],
          ).createShader(rect),
      );

      canvas.drawCircle(
        pos.translate(r * 0.14, r * 0.16),
        r * 0.82,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.4
          ..color = dark.withValues(alpha: 0.5)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.4),
      );

      final specR = r * (isCurrent ? 0.28 + 0.12 * popT : 0.22);
      canvas.drawCircle(
        pos.translate(-r * 0.34, -r * 0.4),
        specR,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              Colors.white.withValues(alpha: isCurrent ? 0.9 : 0.65),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: specR)),
      );

      if (isImam) {
        canvas.drawCircle(
          pos,
          r + 3,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = onAccent.withValues(alpha: 0.5),
        );
      }
    }

    final imamPos = center + Offset(0, -radius);
    final tassel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = dim;
    for (var k = -1; k <= 1; k++) {
      canvas.drawLine(
        imamPos.translate(k * 2.4, baseBead * 1.6),
        imamPos.translate(k * 5.0, baseBead * 1.6 + 14),
        tassel,
      );
    }
  }

  @override
  bool shouldRepaint(BeadRingPainter old) =>
      old.count != count || old.pop != pop || old.total != total;
}

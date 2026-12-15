import 'package:flutter/material.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سهم الدخول للصفوف اللي بتفتح حاجة (سبِك v6 §313): ١٣dp، بلون النص الثانوي
/// بشفافية ٢٨٪، وبيشاور ناحية قراءة المستخدم (شمال في العربي).
///
/// ليه مش أيقونة ولا حرف:
/// - `Icons.chevron_left` معرَّف في Material بـ`matchTextDirection: true`،
///   فFlutter بيعكسه في RTL وبيطلع «›».
/// - حرف «‹» (U+2039) له خاصية bidi-mirrored، فبيتعكس هو كمان في فقرة عربية
///   وبيطلع «›» — ده اللي حصل فعلًا في أول نسخة.
/// فالسهم مرسوم بخطين: مفيش أي حاجة تعكسه، لا اتجاه ولا خط.
class DrillChevron extends StatelessWidget {
  const DrillChevron({super.key, this.size = 13});

  final double size;

  @override
  Widget build(BuildContext context) {
    final palette =
        Theme.of(context).extension<TarteelPaletteExtension>()?.palette;
    final color =
        (palette?.secondaryText ?? Theme.of(context).colorScheme.outline)
            .withValues(alpha: 0.28);
    return ExcludeSemantics(
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _ChevronPainter(color)),
      ),
    );
  }
}

/// رأس السهم على الشمال: بيبدأ من فوق على اليمين وينزل لنص الشمال ويطلع تاني.
class _ChevronPainter extends CustomPainter {
  const _ChevronPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path()
      ..moveTo(size.width * 0.62, size.height * 0.15)
      ..lineTo(size.width * 0.30, size.height * 0.5)
      ..lineTo(size.width * 0.62, size.height * 0.85);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ChevronPainter oldDelegate) => oldDelegate.color != color;
}

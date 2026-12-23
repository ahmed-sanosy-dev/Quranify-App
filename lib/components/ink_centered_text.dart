import 'package:flutter/material.dart';

/// نص بيتوسّط **بحبره** جوه مساحة، مش بصندوقه.
///
/// صندوق النص فيه صعود ونزول (ascent/descent)، فالتوسيط بالصندوق بيسيب الحبر
/// مايل لتحت. مقاس على ٣٩٠×٨٤٤ (٢٤ ديسمبر ٢٠٢٦): أرقام السور وأرقام الآيات
/// جوه الدواير كانت مايلة لتحت. الحل: نقيس حبر النص بـ`TextPainter` ونزحزحه
/// لحد ما مركز الحبر يقع على مركز المساحة.
class InkCenteredText extends StatelessWidget {
  const InkCenteredText({
    super.key,
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    double dy = 0;
    if (boxes.isNotEmpty) {
      final ink = boxes
          .map((box) => box.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      dy = (painter.height / 2) - (ink.top + ink.height / 2);
    }
    painter.dispose();
    return Transform.translate(
      offset: Offset(0, dy),
      child: Text(text, style: style),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// نص بيتوسّط **بحبره** جوه مساحة، مش بصندوقه.
///
/// صندوق النص فيه صعود ونزول (ascent/descent)، فالتوسيط بالصندوق بيسيب الحبر
/// مايل لتحت. مقاس على ٣٩٠×٨٤٤ (٢٤ ديسمبر ٢٠٢٦): أرقام السور وأرقام الآيات
/// جوه الدواير كانت مايلة لتحت.
///
/// **القياس من الفقرة نفسها بعد التخطيط، مش من `TextPainter` مقدّم.** أول
/// نسخة كانت بتحسب الإزاحة بـ`TextPainter` قبل ما يتعمل layout، والفارق
/// بين الستايل اللي بيتحسب والستايل الفعلي (اللي `DefaultTextStyle` بيدمجه
/// وكمان `textHeightBehavior`) خلّى الرقم يفضل تحت المركز **٤٫٣٩dp** — نفس
/// العيب بشكل أصغر. هنا بنقرا حدود الحبر من `RenderParagraph` المرسوم
/// فعلًا (`getBoxesForSelection`) ونزحزح الطفل في الـlayout، فالإزاحة بتتحسب
/// من الحقيقة مش من تقدير، ومواضع الحبر على الشاشة بتشملها.
class InkCenteredText extends StatelessWidget {
  const InkCenteredText({
    super.key,
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => _InkCenter(
        text: text,
        child: Text(text, style: style),
      );
}

class _InkCenter extends SingleChildRenderObjectWidget {
  const _InkCenter({required this.text, required Widget super.child});

  final String text;

  @override
  _RenderInkCenter createRenderObject(BuildContext context) =>
      _RenderInkCenter(text);

  @override
  void updateRenderObject(
      BuildContext context, _RenderInkCenter renderObject) {
    renderObject.text = text;
  }
}

class _RenderInkCenter extends RenderShiftedBox {
  _RenderInkCenter(this.text) : super(null);

  String text;

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.constrain(child.size);
    var dy = 0.0;
    if (child is RenderParagraph && text.isNotEmpty) {
      final boxes = child.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      );
      if (boxes.isNotEmpty) {
        final ink = boxes
            .map((box) => box.toRect())
            .reduce((a, b) => a.expandToInclude(b));
        dy = (child.size.height / 2) - (ink.top + ink.height / 2);
      }
    }
    (child.parentData! as BoxParentData).offset = Offset(0, dy);
  }
}

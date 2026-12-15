// سهم الدخول لازم يشاور شمال (اتجاه القراءة) — مش «›».
//
// ١٥ ديسمبر ٢٠٢٦: أول نسخة استخدمت `Icons.chevron_left` فاتعكست في RTL،
// والتانية استخدمت حرف «‹» (U+2039) اللي بيتعكس هو كمان بالـbidi. الاختبار
// ده بيقيس الرسم نفسه: أعلى بكسل مرسوم لازم يكون على يمين المنتصف (رأس
// السهم على الشمال)، ولو السهم مقلوب بيبقى على الشمال ويفشل.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/drill_chevron.dart';
import 'package:quran_fi/themes/app_themes.dart';

void main() {
  testWidgets('رأس السهم على الشمال في RTL', (tester) async {
    const key = Key('chevron-shot');
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.rtl,
      child: MaterialApp(
        theme: kMihrabTheme.themeData,
        home: const Center(
          child: RepaintBoundary(
            key: key,
            child: ColoredBox(
              color: Color(0xFF000000),
              child: DrillChevron(size: 40),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    late ui.Image image;
    await tester.runAsync(() async {
      image = await boundary.toImage();
    });
    final data = await tester
        .runAsync(() => image.toByteData(format: ui.ImageByteFormat.rawRgba));
    expect(data, isNotNull);
    final bytes = data!.buffer.asUint8List();
    final width = image.width;
    final height = image.height;

    // أعلى بكسل فيه حبر: مكانه الأفقي بيحدد اتجاه السهم.
    int topMostX = -1;
    outer:
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final i = (y * width + x) * 4;
        if (bytes[i] > 20 || bytes[i + 1] > 20 || bytes[i + 2] > 20) {
          topMostX = x;
          break outer;
        }
      }
    }
    expect(topMostX, isNot(-1), reason: 'السهم ما اترسمش خالص');
    expect(topMostX, greaterThan(width ~/ 2),
        reason: 'أعلى نقطة في السهم لازم تكون على اليمين (رأسه على الشمال) — '
            'لو على الشمال يبقى السهم مقلوب «›»');
  });
}

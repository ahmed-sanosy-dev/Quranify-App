// علامة الحاشية: قرص ١٢dp مليان بلون التمييز، الرقم ٨sp جواه، مرفوع ٤dp،
// جوه النص نفسه (WidgetSpan) — وقاعدة الشكل: دايرة بإطار = رقم الآية،
// قرص مليان = علامة حاشية.
//
// الحالة الحرجة اللي الاختبار بيقيسها من التخطيط مش من الكود: العلامة اللي
// بتيجي بعد آخر كلمة في سطر لازم تلف مع الكلمة، مش تنط لوحدها في أول السطر.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/translation_text.dart';

void main() {
  const style = TextStyle(fontSize: 14, height: 1.6, fontFamily: 'Roboto');

  testWidgets('القرص ١٢dp والرقم ٨sp بأرقام عربية-هندية', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: TranslationMarker(number: 1714))),
    ));
    final size = tester.getSize(find.byType(TranslationMarker));
    expect(size.width, TranslationMarker.discSize);
    expect(size.height, TranslationMarker.discSize);
    expect(TranslationMarker.discSize, 12);
    expect(TranslationMarker.raise, 4);

    final digit = tester.widget<Text>(find.text('١٧١٤'));
    expect(digit.style?.fontSize, TranslationMarker.digitSize);
    expect(TranslationMarker.digitSize, 8);
  });

  test('النص اللي فيه قوس مش رقم بيفضل نص: [i.e., stars] مش علامة', () {
    final span = translationSpan(
      text: 'lamps [i.e., stars] and lamps[7] end',
      style: style,
    ) as TextSpan;
    final placeholders = span.children!.whereType<WidgetSpan>().toList();
    expect(placeholders, hasLength(1),
        reason: 'علامة واحدة بس اللي بين قوسين أرقام');
  });

  testWidgets('مفيش عرض بيوقّف فيه القرص لوحده في أول السطر', (tester) async {
    // مسح على عروض من ٨٠ لـ٢٠٠dp: أي عرض بيسيب علامة لوحدها في أول سطر
    // بيفشل. القياس من مواضع القرص على الشاشة، مش من شكل الكود.
    final text = List.generate(
      6,
      (i) => 'word${i}a word${i}b word${i}c[${100 + i}]',
    ).join(' ');

    for (var width = 80.0; width <= 200; width += 4) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              key: const Key('paragraph'),
              width: width,
              child: Text.rich(
                translationSpan(text: text, style: style),
                textAlign: TextAlign.left,
              ),
            ),
          ),
        ),
      ));
      await tester.pump();

      final paragraphLeft =
          tester.getTopLeft(find.byKey(const Key('paragraph'))).dx;
      final markers = find.byType(TranslationMarker);
      expect(markers, findsNWidgets(6));
      for (var i = 0; i < 6; i++) {
        final origin = tester.getTopLeft(markers.at(i));
        expect(origin.dx, greaterThan(paragraphLeft + 0.5),
            reason: 'عرض $width: العلامة رقم $i وقفت في أول السطر لوحدها');
      }
    }
  });
}

// شاشة القبلة: زاوية الكعبة، الانحراف، ورسايل الحسّاس.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/qibla_page.dart';
import 'package:quran_fi/services/compass.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  const PrayerCity rosetta = PrayerCity('رشيد', 31.4044, 30.4164);

  testWidgets('بيعرض زاوية الكعبة والانحراف بالدرجات', (tester) async {
    final controller = StreamController<CompassReading>();
    await tester.pumpWidget(host(QiblaPage(
      readings: controller.stream,
      city: rosetta,
    )));
    controller.add(const CompassReading(heading: 90, needsCalibration: false));
    await tester.pump();
    await tester.pump();

    // زاوية الكعبة من رشيد ١٣٧٫٦٣ → ١٣٨°، والانحراف ٤٨° يمين.
    // ١٥ ديسمبر ٢٠٢٦: قرار المستخدم عربي-هندي في كل الواجهة.
    expect(find.textContaining('١٣٨°'), findsOneWidget);
    // R3-٤: بعد تصحيح الانحراف المغناطيسي (~+٤٫٩° في رشيد):
    // ١٣٧٫٦٣ − (٩٠ + ٤٫٨٩) = ٤٢٫٧٤ → ٤٣° يمين.
    expect(find.text('٤٣° يمين'), findsOneWidget);
    expect(find.text('لف الجهاز في اتجاه السهم'), findsOneWidget);

    controller
        .add(const CompassReading(heading: 137.63, needsCalibration: false));
    await tester.pump();
    await tester.pump();
    expect(find.text('على القبلة'), findsOneWidget);
    expect(find.text('أنت في اتجاه القبلة'), findsOneWidget);
    // مرجع الشمال وكلمة الكعبة موجودين على القرص (R3-٤).
    expect(find.text('ش'), findsOneWidget);
    expect(find.text('الكعبة'), findsOneWidget);

    controller.add(const CompassReading(heading: 100, needsCalibration: false));
    await tester.pump();
    await tester.pump();
    expect(find.text('٣٣° يمين'), findsOneWidget);

    // R3-١: الانحراف السالب «يسار» مش «شمال» (قراءة ٢٠٠° في رشيد = −٦٢٫٣٧).
    controller.add(const CompassReading(heading: 200, needsCalibration: false));
    await tester.pump();
    await tester.pump();
    expect(find.text('٦٧° يسار'), findsOneWidget);

    await controller.close();
  });

  testWidgets('R3-٤: قبل أول قراءة مفيش قرص كاذب ولا سهم عند ٠°',
      (tester) async {
    final controller = StreamController<CompassReading>();
    await tester.pumpWidget(host(QiblaPage(
      readings: controller.stream,
      city: rosetta,
    )));
    await tester.pump();

    // الشاشة بتقول إنها بتستنى الحسّاس، مش بتدّي قراءة وهمية.
    expect(find.text('بنستنى قراءة حسّاس الاتجاه…'), findsOneWidget);
    expect(find.text('لف الجهاز في اتجاه السهم'), findsNothing);
    expect(find.text('أنت في اتجاه القبلة'), findsNothing);
    expect(find.text('الكعبة'), findsNothing);

    // أول قراءة بتشغّل القرص بمرجع الشمال.
    controller.add(const CompassReading(heading: 90, needsCalibration: false));
    await tester.pump();
    await tester.pump();
    expect(find.text('بنستنى قراءة حسّاس الاتجاه…'), findsNothing);
    expect(find.text('ش'), findsOneWidget);

    await controller.close();
  });

  testWidgets('رسالة واضحة لو الحسّاس مش متاح', (tester) async {
    final controller = StreamController<CompassReading>();
    await tester.pumpWidget(host(QiblaPage(
      readings: controller.stream,
      city: rosetta,
    )));
    controller.addError(StateError('no magnetometer'));
    await tester.pump();
    await tester.pump();

    expect(find.text('حسّاس الاتجاه مش متاح'), findsOneWidget);
    // ١٥ ديسمبر ٢٠٢٦: قرار المستخدم عربي-هندي في كل الواجهة.
    expect(find.textContaining('١٣٨°'), findsOneWidget);

    await controller.close();
  });

  testWidgets('رسالة معايرة لو قراءة المغناطيسية برة المدى', (tester) async {
    final controller = StreamController<CompassReading>();
    await tester.pumpWidget(host(QiblaPage(
      readings: controller.stream,
      city: rosetta,
    )));
    controller.add(const CompassReading(heading: 90, needsCalibration: true));
    await tester.pump();
    await tester.pump();

    expect(find.text('الحسّاس محتاج معايرة'), findsOneWidget);

    await controller.close();
  });
}

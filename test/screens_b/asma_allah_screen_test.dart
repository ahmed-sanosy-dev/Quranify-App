import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/asma_allah.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/asma_allah_screen.dart';

import 'sb_harness.dart';

void main() {
  setUpAll(loadSbFonts);

  testWidgets('تحميل: سكيلتون الشبكة', (WidgetTester tester) async {
    sizeSb(tester);
    final Completer<List<AsmaName>> pending = Completer<List<AsmaName>>();
    await tester.pumpWidget(
      sbHost(AsmaAllahScreenB(load: () => pending.future)),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.asmaLoadingSubtitle), findsOneWidget);
    expect(find.text('الرحمن'), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/asma_loading.png'),
    );
  });

  testWidgets('فاضي: مفيش أسماء — سبب + امسح البحث', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(AsmaAllahScreenB(load: () async => <AsmaName>[])),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.asmaEmptySubtitle), findsOneWidget);
    expect(find.text(SbStrings.asmaEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.asmaEmptyAction), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/asma_empty.png'),
    );
  });

  testWidgets('خطأ: بيسمّي اللي فشل (المحتوى المحلي)', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        AsmaAllahScreenB(
          load: () => Future<List<AsmaName>>.error(StateError('boom')),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.asmaErrorSubtitle), findsOneWidget);
    expect(find.text(SbStrings.asmaErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.retry), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/asma_error.png'),
    );
  });

  testWidgets('نص طويل: معنى طويل بيتقص في سطرين', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    const List<AsmaName> long = <AsmaName>[
      AsmaName(
        1,
        'الله',
        'الجامع لكل صفات الكمال والجلال، الموصوف بكل كمال مطلق بلا تشبيه '
            'ولا تمثيل ولا تكييف',
      ),
      AsmaName(2, 'الرحمن', 'الواسع الرحمة بكل خلقه في الدنيا'),
      AsmaName(3, 'الرحيم', 'رحمة خاصة بالمؤمنين'),
      AsmaName(4, 'الملك', 'المالك المتصرف في ملكه كيف يشاء'),
    ];
    await tester.pumpWidget(sbHost(AsmaAllahScreenB(load: () async => long)));
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('ولا تكييف'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/asma_longtext.png'),
    );
  });

  testWidgets('محتوى: العدّ في سطر واحد والاسم بخط القرآن', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(AsmaAllahScreenB(load: () async => asmaAllah)),
    );
    await settleSb(tester);

    expect(find.text('٩٩ اسمًا · من ٩٩'), findsOneWidget);
    expect(find.text('الرحمن'), findsOneWidget);
    expect(latinDigitTexts(tester), isEmpty);
    expect(smallTapTargets(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/asma_ready.png'),
    );
  });

  testWidgets('البحث بيقلّل النتائج، والبحث الفاضي بيرجّع الكل', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(AsmaAllahScreenB(load: () async => asmaAllah)),
    );
    await settleSb(tester);

    await tester.enterText(find.byType(TextField), 'الرحيم');
    await settleSb(tester);
    expect(find.text('الرحيم'), findsWidgets);
    expect(find.text('الملك'), findsNothing);

    await tester.enterText(find.byType(TextField), '');
    await settleSb(tester);
    expect(find.text('الملك'), findsOneWidget);
  });

  testWidgets('الورقة السفلية بتلزق في القاع والفاضي فوقها', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(AsmaAllahScreenB(load: () async => asmaAllah)),
    );
    await settleSb(tester);

    await tester.tap(find.text('الرحمن'));
    // الورقة بتطلع بأنيميشن ٢٥٠ms — بنستناه يخلص قبل ما نقيس مكانها.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settleSb(tester);

    final Finder sheet =
        find.byKey(const ValueKey<String>('sb-bottom-sheet'));
    expect(sheet, findsOneWidget);
    final Rect rect = tester.getRect(sheet);
    // ملزوقة في القاع…
    expect(rect.bottom, closeTo(kSbLogical.height, 0.5));
    // …وارتفاعها على قد محتواها، مش الشاشة كلها.
    expect(rect.height, lessThan(kSbLogical.height * 0.5));
    // والمعنى كامل جوه الورقة.
    expect(find.textContaining('رحمة واسعة'), findsWidgets);
  });
}

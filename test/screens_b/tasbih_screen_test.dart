import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/tasbih_screen.dart';

import 'sb_harness.dart';

const SbTasbihData _data = SbTasbihData(
  adhkar: kTasbihAdhkar,
  count: 12,
  target: 33,
);

void main() {
  setUpAll(loadSbFonts);

  testWidgets('تحميل: حلقة باهتة بنفس المقاس', (WidgetTester tester) async {
    sizeSb(tester);
    final Completer<SbTasbihData> pending = Completer<SbTasbihData>();
    await tester.pumpWidget(sbHost(TasbihScreenB(load: () => pending.future)));
    await settleSb(tester);

    expect(find.text(SbStrings.tasbihLoadingSubtitle), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('sb-tasbih-ring')), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/tasbih_loading.png'),
    );
  });

  testWidgets('فاضي: مفيش أذكار — سبب + «ابدأ التسبيح»', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => const SbTasbihData(adhkar: <TasbihDhikr>[]),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.tasbihEmptySubtitle), findsOneWidget);
    expect(find.text(SbStrings.tasbihEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.tasbihEmptyAction), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/tasbih_empty.png'),
    );
  });

  testWidgets('خطأ: الحفظ فشل — العدّاد ما بيتصفرش', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () => Future<SbTasbihData>.error(StateError('boom')),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.tasbihErrorSubtitle), findsOneWidget);
    expect(find.text(SbStrings.tasbihErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.tasbihContinueWithoutSave), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/tasbih_error.png'),
    );
  });

  testWidgets('نص طويل: ذكر طويل بيلف جوّه الشاشة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => SbTasbihData(
            adhkar: const <TasbihDhikr>[
              TasbihDhikr(
                text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ، '
                    'عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، '
                    'وَمِدَادَ كَلِمَاتِهِ',
                entryIds: <String>['entry-000069'],
              ),
              TasbihDhikr(
                text: 'الْحَمْدُ لِلَّهِ',
                entryIds: <String>['entry-000106'],
              ),
            ],
            count: 7,
            target: 100,
          ),
        ),
      ),
    );
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('مِدَادَ كَلِمَاتِهِ'), findsWidgets);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/tasbih_longtext.png'),
    );
  });

  testWidgets('محتوى: العدّ مرة واحدة والهدف مرة واحدة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => _data,
          onSave: (int count, int index) async {},
        ),
      ),
    );
    await settleSb(tester);

    // العدّاد في الحلقة بس، والهدف في «من ٣٣» بس.
    expect(find.text('١٢'), findsOneWidget);
    expect(find.text('من ٣٣'), findsOneWidget);
    expect(find.textContaining('٣٣'), findsOneWidget);
    expect(latinDigitTexts(tester), isEmpty);
    expect(smallTapTargets(tester), isEmpty);
    // الحلقة كلها هدف اللمس، مش أيقونة صغيرة.
    final Size ring =
        tester.getSize(find.byKey(const ValueKey<String>('sb-tasbih-ring')));
    expect(ring.width, greaterThanOrEqualTo(48));
    expect(ring.height, greaterThanOrEqualTo(48));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/tasbih_ready.png'),
    );
  });

  testWidgets('الدوس على الحلقة بيزوّد العدّاد، والتصفير بيرجّعه', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(TasbihScreenB(load: () async => _data)));
    await settleSb(tester);

    await tester.tap(find.byKey(const ValueKey<String>('sb-tasbih-ring')));
    await tester.pump();
    expect(find.text('١٣'), findsOneWidget);
    expect(find.text('١٢'), findsNothing);

    await tester.tap(find.text(SbStrings.tasbihReset));
    await tester.pump();
    expect(find.text('٠'), findsOneWidget);
  });

  testWidgets('اختيار ذكر تاني بيصفّر العدّاد ويغيّر النص', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(TasbihScreenB(load: () async => _data)));
    await settleSb(tester);

    expect(find.text(kTasbihAdhkar[0].text), findsWidgets);
    await tester.tap(find.byKey(const ValueKey<String>('sb-tasbih-chip-2')));
    await tester.pump();

    expect(find.text(kTasbihAdhkar[2].text), findsWidgets);
    expect(find.text('٠'), findsOneWidget);
  });

  // عيب اتكشف في اختبار الترقية على محاكي: العدّاد كان محلي في الشاشة، فلو
  // النظام قتل التطبيق قبل ما المستخدم يدوس «حفظ الورد» الرقم بيروح صفر.
  testWidgets('كل تسبيحة بتتبلّغ للباني فورًا (حفظ مع كل ضغطة)', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    final List<int> saved = <int>[];
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => _data,
          onCountChanged: (int count, int target, int index) async {
            saved.add(count);
          },
        ),
      ),
    );
    await settleSb(tester);

    await tester.tap(find.byKey(const ValueKey<String>('sb-tasbih-ring')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('sb-tasbih-ring')));
    await tester.pump();
    expect(saved, <int>[13, 14],
        reason: 'الرقم لازم يوصل للتخزين مع كل ضغطة، مش عند الخروج');

    await tester.tap(find.text(SbStrings.tasbihReset));
    await tester.pump();
    expect(saved.last, 0, reason: 'التصفير كمان لازم يتحفظ');
  });

  // النص التاني من نفس العيب: الشاشة كانت بتبدأ من صفر دايمًا لأن محدش
  // بيقرا العدّ المحفوظ عند الفتح — الحفظ لوحده مش كفاية.
  testWidgets('العدّ المحفوظ بيظهر عند الفتح', (WidgetTester tester) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => const SbTasbihData(
            adhkar: kTasbihAdhkar,
            count: 17,
            target: 33,
          ),
        ),
      ),
    );
    await settleSb(tester);
    expect(find.text('١٧'), findsOneWidget,
        reason: 'العدّ المحفوظ لازم يظهر زي ما هو، مش صفر');
  });

  testWidgets('الحفظ بينادي بالعدّ الحالي', (WidgetTester tester) async {
    sizeSb(tester);
    int? savedCount;
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => _data,
          onSave: (int count, int index) async => savedCount = count,
        ),
      ),
    );
    await settleSb(tester);

    await tester.tap(find.text(SbStrings.tasbihSave));
    await tester.pump();
    expect(savedCount, 12);
  });
}

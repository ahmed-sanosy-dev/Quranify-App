// سطح خيارات الآية (§١٩٫٥): بطاقة ٧٠dp بنصف قطر ٢٠، خمسة عناصر من اليمين:
// تشغيل الآية · تفسير · نسخ · مشاركة · حفظ، والأول بلون التمييز. مش bottom
// sheet: بتتثبّت ١٨dp تحت الآية وبتحافظ عليها بألوانها الكاملة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/verse_options_card.dart';

void main() {
  testWidgets('المقاسات وترتيب العناصر من اليمين', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 358,
              child: VerseOptionsCard(onPick: (_) {}),
            ),
          ),
        ),
      ),
    ));

    final card = tester.getSize(find.byType(VerseOptionsCard));
    expect(card.height, VerseOptionsCard.height);
    expect(card.width, 358);

    final labels = VerseOptionsCard.items.map((item) => item.label).toList();
    expect(labels, <String>['تشغيل الآية', 'تفسير', 'نسخ', 'مشاركة', 'حفظ']);

    // أول عنصر (تشغيل الآية) على اليمين.
    final playX = tester.getCenter(find.text('تشغيل الآية')).dx;
    final saveX = tester.getCenter(find.text('حفظ')).dx;
    expect(playX, greaterThan(saveX));
  });

  testWidgets('الضغط بيرجّع الخيار الصح', (tester) async {
    VerseOption? picked;
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 358,
              child: VerseOptionsCard(onPick: (option) => picked = option),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('نسخ'));
    expect(picked, VerseOption.copy);
  });

  testWidgets('البطاقة بتتفتح تحت الآية بـ١٨dp ومش بتغطيها', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showVerseOptionsCard(
                context,
                anchor: const Rect.fromLTWH(40, 300, 300, 40),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    final card = tester.getRect(find.byType(VerseOptionsCard));
    expect(card.top, 300 + 40 + VerseOptionsCard.anchorGap);
    expect(card.left, VerseOptionsCard.sideInset);
  });

  testWidgets('لو مفيش مساحة تحت، البطاقة بتطلع فوق الآية', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showVerseOptionsCard(
                context,
                anchor: const Rect.fromLTWH(20, 700, 350, 40),
              ),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    final card = tester.getRect(find.byType(VerseOptionsCard));
    expect(card.bottom, lessThanOrEqualTo(700));
  });

  testWidgets('«مشاركة» بتفتح اختيار نص/صورة في نفس لغة البطاقة',
      (tester) async {
    VerseShareChoice? picked;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                picked = await showVerseShareChoiceCard(
                  context,
                  anchor: const Rect.fromLTWH(40, 300, 300, 40),
                );
              },
              child: const Text('مشاركة'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('مشاركة'));
    await tester.pumpAndSettle();

    expect(find.text('مشاركة كنص'), findsOneWidget);
    expect(find.text('مشاركة كصورة'), findsOneWidget);

    await tester.tap(find.text('مشاركة كصورة'));
    await tester.pumpAndSettle();
    expect(picked, VerseShareChoice.image);
  });
}

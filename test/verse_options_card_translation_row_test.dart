// صف الترجمة في بطاقة خيارات الآية (قرار ١٦ ديسمبر ٢٠٢٦): الخمسة زي ما هم،
// وتحتهم صف قيمة كامل العرض «الترجمة · اللغة · المترجم · سهم». البطاقة ١٤٢.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/verse_options_card.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // ٢١ ديسمبر ٢٠٢٦: الصف بقى بيعرض اختيار المستخدم، والافتراضي عربي.
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الارتفاع ١٤٢ = صف العناصر ٧٠ + صف القيمة ٧٢', () {
    expect(VerseOptionsCard.rowHeight, 70);
    expect(VerseOptionsCard.valueRowHeight, 72);
    expect(VerseOptionsCard.height, 142);
    // الخمسة زي ما هم — الترجمة صف مش عنصر سادس.
    expect(VerseOptionsCard.items, hasLength(5));
    expect(
      VerseOptionsCard.items.map((item) => item.option),
      isNot(contains(VerseOption.translate)),
    );
  });

  testWidgets('الصف بيعرض القيمة من meta.json وبيبلّغ عن الترجمة',
      (tester) async {
    VerseOption? picked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 358,
            child: VerseOptionsCard(onPick: (option) => picked = option),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    const meta = kArabicMukhtasarMeta;
    expect(find.text(translationRowLabel(meta)), findsOneWidget);
    expect(find.text('الترجمة'), findsOneWidget);
    expect(find.byIcon(Icons.public), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);

    await tester.tap(find.text('الترجمة'));
    expect(picked, VerseOption.translate);
  });

  testWidgets('على شاشة ٣٩٠×٨٤٤ البطاقة ١٤٢ من غير فايض', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 358,
            child: VerseOptionsCard(onPick: (_) {}),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(VerseOptionsCard)).height, 142);
  });

  testWidgets('آية قريبة من آخر الشاشة: البطاقة بتقلب فوقها', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const anchor = Rect.fromLTWH(20, 700, 350, 40);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => showVerseOptionsCard(context, anchor: anchor),
              child: const Text('افتح'),
            ),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();

    final cardTop = tester.getTopLeft(find.byType(VerseOptionsCard)).dy;
    expect(cardTop + VerseOptionsCard.height, lessThanOrEqualTo(anchor.top),
        reason: 'مفيش مساحة تحت: البطاقة فوق الآية');
  });
}

// عيب ٤ (١٠ ديسمبر ٢٠٢٦): صفحة المصحف كانت بتتقص من تحت وشريط التنقل بيركب
// عليها. الاختبار ده يثبت إن أطول صفحة بتدخل كاملة في ٣٩٠×٨٤٤ بدون تمرير،
// وإن آخر سطر ورقم الآية جواهم مش تحت الشريط.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';

const Size kLogical = Size(390, 844);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MushafPages pages;
  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  int longestPage() {
    var bestPage = 1;
    var bestChars = 0;
    for (final page in pages.pages) {
      final chars = page.verses.fold<int>(0, (sum, v) => sum + v.uthmani.length);
      if (chars > bestChars) {
        bestChars = chars;
        bestPage = page.index;
      }
    }
    return bestPage;
  }

  test('أطول صفحة في المصحف هي ٥٥٢', () {
    expect(longestPage(), 552);
  });

  test('fitMushafFontSize يختار حجمًا يدخل في الارتفاع المتاح', () {
    final page = pages.page(longestPage());
    const style = TextStyle(fontSize: 26, height: 1.75);
    const double maxWidth = 390 - 2 * 16;
    const double maxHeight = 844 - 56 - 64;

    final fitted = fitMushafFontSize(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      baseStyle: style,
      buildSpans: (size) => page.verses
          .map((v) => TextSpan(text: '${v.uthmani} ﴿${arabicDigits(v.ayah)}﴾ '))
          .toList(),
    );
    expect(fitted, lessThanOrEqualTo(26));
    expect(fitted, greaterThanOrEqualTo(11));

    final painter = TextPainter(
      text: TextSpan(
        children: page.verses
            .map((v) => TextSpan(text: '${v.uthmani} ﴿${arabicDigits(v.ayah)}﴾ '))
            .toList(),
        style: style.copyWith(fontSize: fitted),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    )..layout(maxWidth: maxWidth);
    expect(painter.height, lessThanOrEqualTo(maxHeight));
  });

  testWidgets('أطول صفحة تدخل كاملة على ٣٩٠×٨٤٤ من غير تمرير ولا قص',
      (tester) async {
    tester.view.physicalSize = kLogical * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final page = longestPage();

    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MushafPagesPage(
          mushaf: mushaf,
          pages: pages,
          initialPage: page,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);
    // مفيش تمرير داخل الصفحة: النص دخل كامل بالحجم المختار.
    expect(
      find.descendant(
        of: find.byType(PageView),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );

    // آخر سطر في النص فوق شريط التنقل، مش تحته.
    final bodyFinder = find.byWidgetPredicate((widget) =>
        widget is Text &&
        widget.textSpan is TextSpan &&
        (widget.textSpan as TextSpan).children != null &&
        (widget.textSpan as TextSpan).children!.length > 2);
    expect(bodyFinder, findsOneWidget);
    final bodyRect = tester.getRect(bodyFinder);

    final barFinder = find.text('صفحة ${arabicDigits(page)}');
    expect(barFinder, findsOneWidget);
    final barRect = tester.getRect(barFinder);

    expect(bodyRect.bottom, lessThanOrEqualTo(barRect.top));
    expect(bodyRect.bottom, lessThanOrEqualTo(kLogical.height));
  });
}

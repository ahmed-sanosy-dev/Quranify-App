// بحث الأذكار: بيتجاهل التشكيل والهمزات، وبيوري حالة فاضية لما مفيش نتيجة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/services/arabic_search.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

Future<void> waitForList(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)));
    await tester.pump();
    if (finder.evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<AzkarSection> sections;
  setUpAll(() async {
    sections = await const AzkarRepository().load();
  });

  test('التطبيع بيشيل التشكيل ويوحّد الهمزات والأرقام', () {
    expect(normalizeArabicForSearch('اللَّهُمَّ'), 'اللهم');
    expect(normalizeArabicForSearch('اللهم'), 'اللهم');
    expect(arabicContains('اللَّهُمَّ إني أسألك', 'اللهم'), isTrue);
    expect(arabicContains('سبحان الله وبحمده', 'اللهم'), isFalse);
    expect(arabicContains('أذكار المساء', 'اذكار'), isTrue);
    expect(arabicContains('صلاة', 'صلاه'), isTrue);
    expect(arabicContains('الجزء ١٨', '18'), isTrue);
  });

  testWidgets('بحث «اللهم» بلا تشكيل بيلاقي الأقسام زي المشكّل بالظبط',
      (tester) async {
    // القسم المتوقع: أول قسم فيه «اللهم» بعد التطبيع.
    final expected = sections.firstWhere(
      (section) =>
          arabicContains(section.arabicTitle, 'اللهم') ||
          section.items.any((item) => arabicContains(item.arabic, 'اللهم')),
    );

    await tester.pumpWidget(host(const AzkarPage()));
    await waitForList(tester, find.byType(ListTile));

    final field = find.byType(TextField);
    await tester.enterText(field, 'اللهم');
    await tester.pump();
    expect(find.text('مفيش نتايج'), findsNothing,
        reason: '«اللهم» بلا تشكيل لازم تلاقي نتايج');
    expect(find.text(expected.arabicTitle), findsOneWidget);

    await tester.enterText(field, 'اللَّهُمَّ');
    await tester.pump();
    expect(find.text(expected.arabicTitle), findsOneWidget);
  });

  testWidgets('مفيش نتايج: رسالة واضحة بدل شاشة فاضية', (tester) async {
    await tester.pumpWidget(host(const AzkarPage()));
    await waitForList(tester, find.byType(ListTile));

    await tester.enterText(find.byType(TextField), 'ززززز');
    await tester.pump();

    expect(find.text('مفيش نتايج'), findsOneWidget);
    expect(find.text('جرّب كلمة تانية أو امسح البحث'), findsOneWidget);
  });
}

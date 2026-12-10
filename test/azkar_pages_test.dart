// اختبارات شاشة الأذكار: الأقسام، فتح قسم، وعرض النص كما هو.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<AzkarSection> sections;

  setUpAll(() async {
    sections = await const AzkarRepository().load();
  });

  Widget host(Widget child) => MaterialApp(
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: child,
      );

  testWidgets('قائمة الأذكار تعرض أول قسم بعد التحميل', (tester) async {
    await tester.pumpWidget(host(const AzkarPage()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text(sections.first.title).evaluate().isNotEmpty) break;
    }
    expect(find.text(sections.first.title), findsOneWidget);
  });

  testWidgets('فتح قسم يعرض نصه العربي كما هو', (tester) async {
    final section = sections.firstWhere(
        (s) => s.items.any((item) => item.arabic.isNotEmpty));
    final item = section.items.firstWhere((i) => i.arabic.isNotEmpty);
    await tester.pumpWidget(host(AzkarSectionPage(section: section)));
    await tester.pump();
    expect(find.text(item.arabic), findsOneWidget);
  });

  testWidgets('قائمة الأذكار تعرض العنوان العربي وسطر إسناد باسم القسم الأصلي',
      (tester) async {
    await tester.pumpWidget(host(const AzkarPage()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text(sections.first.arabicTitle).evaluate().isNotEmpty) break;
    }
    expect(find.text(sections.first.arabicTitle), findsOneWidget);
    expect(find.text(sections.first.title), findsOneWidget);
  });

  testWidgets('فتح قسم يعرض عنوانه العربي في الشريط والاسم الأصلي أعلاه',
      (tester) async {
    final section = sections.first;
    await tester.pumpWidget(host(AzkarSectionPage(section: section)));
    await tester.pump();
    expect(find.text(section.arabicTitle), findsOneWidget);
    expect(find.text(section.title), findsOneWidget);
  });
}

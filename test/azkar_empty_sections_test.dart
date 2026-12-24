// عيب R4-٥: ٢٢ قسمًا في المصدر كل أحذيتهم بلا نص عربي — ما تظهرش في القائمة،
// والنقص يتقال صراحةً في «عن التطبيق».
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/screens_b/licenses_screen.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Widget host(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

Future<void> waitFor(WidgetTester tester, Finder finder) async {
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

  test('المصدر فيه ٢٢ قسمًا بلا نص عربي و٤٩ ذكرًا فاضيًا (تحقق من البيانات)',
      () {
    final emptySections = sections.where((section) =>
        section.items.every((item) => item.arabic.trim().isEmpty));
    final emptyItems = sections
        .expand((section) => section.items)
        .where((item) => item.arabic.trim().isEmpty);
    expect(sections.length, 134);
    expect(emptySections.length, 22);
    expect(emptyItems.length, 49);
    // ومفيش حقل عربي تاني في المصدر: النص الغائب غائب فعلًا.
    expect(emptyItems.every((item) => item.translation.isNotEmpty), isTrue);
  });

  testWidgets('الأقسام الفاضية مش ظاهرة في قائمة الأذكار', (tester) async {
    await tester.pumpWidget(host(const AzkarPage()));
    await waitFor(tester, find.byType(ListTile));

    final emptySection =
        sections.firstWhere((s) => s.items.every((i) => i.arabic.trim().isEmpty));
    expect(find.text(emptySection.arabicTitle), findsNothing,
        reason: 'قسم بلا نص عربي ما يظهرش في القائمة');
    expect(find.textContaining('٠ ذكرًا'), findsNothing);
  });

  testWidgets('«التراخيص والإسناد» بتقول إن ٢٢ قسمًا نصهم العربي مش متوفر',
      (tester) async {
    // النص ده بقى تحت نص الإسناد الكامل — الفيو لازم يبني الصفحة كلها.
    tester.view.physicalSize = const Size(600, 30000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(host(const LicensesScreenB()));
    await tester.pumpAndSettle();

    expect(find.textContaining('٢٢ قسمًا'), findsOneWidget);
    expect(find.textContaining('٤٩ ذكرًا'), findsOneWidget);
  });
}

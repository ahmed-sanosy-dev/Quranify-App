// اختبارات شاشة المصحف بالصفحات: القلب، القفز بالصفحة وبالجزء، والمدخل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late MushafPages pages;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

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

  testWidgets('تفتح على الصفحة ١ وفيها الفاتحة كاملة', (tester) async {
    await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    expect(find.textContaining('صفحة ١'), findsWidgets);
    expect(find.textContaining('سورة الفاتحة'), findsOneWidget);
    // سبع آيات الفاتحة: أولها وآخرها ظاهران في النص.
    final fatiha = pages.page(1).verses;
    expect(fatiha.length, 7);
    expect(find.textContaining(fatiha.first.uthmani, findRichText: true),
        findsOneWidget);
    expect(find.textContaining(fatiha.last.uthmani, findRichText: true),
        findsOneWidget);
  });

  testWidgets('القلب للأمام ينتقل إلى الصفحة ٢ ويظهر عنوان البقرة', (tester) async {
    await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    await tester.drag(find.byType(PageView), const Offset(650, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.textContaining('صفحة ٢'), findsWidgets);
    expect(find.textContaining('سورة البقرة'), findsOneWidget);
    // البسملة سطر مستقل في مطلع البقرة.
    final basmala = pages.page(2).basmala!;
    expect(find.textContaining(basmala), findsWidgets);
  });

  testWidgets('القفز بالجزء ٣٠ يوصل إلى صفحة بداية الجزء', (tester) async {
    await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    await tester.tap(find.textContaining('الجزء ١'));
    await tester.pumpAndSettle();
    expect(find.text('اذهب إلى جزء'), findsOneWidget);

    // آخر خانة في شبكة الأجزاء هي الجزء ٣٠.
    final thirty = find.text('٣٠');
    expect(thirty, findsWidgets);
    await tester.tap(thirty.last);
    await tester.pumpAndSettle();

    final start = pages.juzStarts[30]!;
    expect(find.textContaining('صفحة ${_arabic(start)}'), findsWidgets);
    expect(find.textContaining('الجزء ٣٠'), findsWidgets);
  });

  testWidgets('القفز برقم صفحة يفتح الصفحة المطلوبة', (tester) async {
    await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    // ٢١ ديسمبر ٢٠٢٦: زرار «صفحة» المنفصل اتشال — «صفحة ١» في نص
      // الشريط بقت هي اللي بتفتح «اذهب إلى صفحة».
      await tester.tap(find.byWidgetPredicate((w) =>
          w is TextButton &&
          w.child is Text &&
          (w.child! as Text).data!.startsWith('صفحة ')));
    await tester.pumpAndSettle();
    expect(find.text('اذهب إلى صفحة'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '٤٢');
    await tester.tap(find.text('اذهب'));
    await tester.pumpAndSettle();

    expect(find.textContaining('صفحة ٤٢'), findsWidgets);
    // آية الكرسي في صفحة ٤٢.
    final kursi = mushaf.verse(2, 255)!.uthmani;
    expect(find.textContaining(kursi, findRichText: true), findsOneWidget);
  });
}

String _arabic(int value) {
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$value'.split('').map((c) {
    final n = int.tryParse(c);
    return n == null ? c : digits[n];
  }).join();
}

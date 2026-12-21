// عيوب R1 (المصحف والبحث) — كل اختبار بيقفل عيبًا واحدًا من قايمة R4.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/mushaf_position.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// تحميل نص المصحف بيحصل في isolate، فلازم وقت حقيقي مش وقت وهمي.
Future<void> settleLoad(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 25),
        ));
    await tester.pump();
    if (find.text('الفاتحة').evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late MushafPages pages;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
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

  group('بحث المصحف', () {
    testWidgets('ب١: بحث بلا نتيجة بيوري رسالة مش شاشة فاضية', (tester) async {
      await tester.pumpWidget(host(const MushafPage()));
      await settleLoad(tester);

      await tester.enterText(find.byType(TextField), 'زززززز');
      await tester.pump();

      expect(find.text('مفيش سورة بالاسم أو الرقم ده'), findsOneWidget);
    });

    testWidgets('ب٢: «١٨» بالأرقام العربية بيلاقي الكهف', (tester) async {
      await tester.pumpWidget(host(const MushafPage()));
      await settleLoad(tester);

      await tester.enterText(find.byType(TextField), '١٨');
      await tester.pump();

      expect(find.text('الكهف'), findsOneWidget);
      expect(find.text('الفاتحة'), findsNothing);
    });

    testWidgets('ب٣: زر المسح بيرجّع كل السور', (tester) async {
      await tester.pumpWidget(host(const MushafPage()));
      await settleLoad(tester);

      await tester.enterText(find.byType(TextField), 'الكهف');
      await tester.pump();
      expect(find.text('الفاتحة'), findsNothing);

      await tester.tap(find.byTooltip('مسح البحث'));
      await tester.pump();

      expect(find.text('الفاتحة'), findsOneWidget);
    });

    testWidgets('ب٣: عدّاد النتايج ظاهر في بحث الآيات', (tester) async {
      await tester.pumpWidget(host(const MushafPage()));
      await settleLoad(tester);

      await tester.tap(find.text('الآيات'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'الرحمن');
      await tester.pump();

      expect(find.textContaining('نتيجة'), findsOneWidget);
    });
  });

  group('المصحف بالصفحات', () {
    testWidgets('و١: آخر صفحة وقف عليها المستخدم بتتفتح تاني', (tester) async {
      await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
      await tester.pump();

      await tester.drag(find.byType(PageView), const Offset(650, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفحة ٢'), findsWidgets);

      // شاشة جديدة بنفس التطبيق: لازم تفتح على الصفحة المحفوظة.
      await tester.pumpWidget(host(const SizedBox()));
      await tester.pump();
      await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('صفحة ٢'), findsWidgets);
    });

    testWidgets('و٢: «اذهب إلى صفحة» بتستبدل الرقم مش بتضيف عليه',
        (tester) async {
      await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
      await tester.pump();

      // ٢١ ديسمبر ٢٠٢٦: زرار «صفحة» المنفصل اتشال — «صفحة ١» في نص
      // الشريط بقت هي اللي بتفتح «اذهب إلى صفحة».
      await tester.tap(find.byWidgetPredicate((w) =>
          w is TextButton &&
          w.child is Text &&
          (w.child! as Text).data!.startsWith('صفحة ')));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.selection.baseOffset, 0);
      expect(field.controller!.selection.extentOffset, 1);

      await tester.enterText(find.byType(TextField), '5');
      await tester.tap(find.text('اذهب'));
      await tester.pumpAndSettle();

      expect(find.textContaining('صفحة ٥'), findsWidgets);
    });

    testWidgets('و٢: رقم صفحة غلط بيوري رسالة بدل ما يترمي بصمت',
        (tester) async {
      await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
      await tester.pump();

      // ٢١ ديسمبر ٢٠٢٦: زرار «صفحة» المنفصل اتشال — «صفحة ١» في نص
      // الشريط بقت هي اللي بتفتح «اذهب إلى صفحة».
      await tester.tap(find.byWidgetPredicate((w) =>
          w is TextButton &&
          w.child is Text &&
          (w.child! as Text).data!.startsWith('صفحة ')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '٩٩٩');
      await tester.tap(find.text('اذهب'));
      await tester.pumpAndSettle();

      expect(find.textContaining('اكتب رقم صفحة من ١ إلى'), findsOneWidget);
      expect(find.text('اذهب إلى صفحة'), findsOneWidget);
    });

    testWidgets('و٣: صفحة ٦٠٤ فيها أسماء الإخلاص والفلق والناس',
        (tester) async {
      await tester.pumpWidget(host(MushafPagesPage(
        mushaf: mushaf,
        pages: pages,
        initialPage: 604,
      )));
      await tester.pump();

      expect(find.text('سورة الإخلاص'), findsWidgets);
      expect(find.text('سورة الفلق'), findsWidgets);
      expect(find.text('سورة الناس'), findsWidgets);
    });

    testWidgets('و٤: تكبير الخط بيكبّر النص فعلًا', (tester) async {
      await tester.pumpWidget(host(MushafPagesPage(
        mushaf: mushaf,
        pages: pages,
        initialPage: 604,
      )));
      await tester.pump();

      double bodySize() {
        final finder = find.byWidgetPredicate((widget) =>
            widget is Text &&
            widget.textSpan is TextSpan &&
            (widget.textSpan as TextSpan).children != null &&
            (widget.textSpan as TextSpan).children!.length > 2);
        return tester.widget<Text>(finder.first).textSpan!.style!.fontSize!;
      }

      final before = bodySize();
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip('خيارات الصفحة'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('تكبير الخط'));
        await tester.pumpAndSettle();
      }
      expect(bodySize(), greaterThan(before));
      expect(await MushafPosition.fontScale(), greaterThan(1.0));
    });

    testWidgets('و٦: ورقة التفسير بتعرض اسم السورة ورقم الآية', (tester) async {
      await tester.pumpWidget(host(Scaffold(
        body: TafsirSheet(
          verses: <QuranVerse>[pages.page(1).verses.first],
          mushaf: mushaf,
        ),
      )));
      await tester.pump();

      expect(find.text('سورة الفاتحة · آية ١'), findsOneWidget);
      expect(find.byTooltip('إغلاق'), findsOneWidget);
    });

    testWidgets('و٥: العلامة المرجعية بتتحفظ وبترجع', (tester) async {
      await tester.pumpWidget(host(MushafPagesPage(
        mushaf: mushaf,
        pages: pages,
        initialPage: 3,
      )));
      await tester.pump();

      expect(find.byIcon(Icons.bookmark_border), findsOneWidget);
      await tester.tap(find.byTooltip('علامة مرجعية'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
      expect(await MushafPosition.bookmarks(), contains(3));

      await tester.pumpWidget(host(const SizedBox()));
      await tester.pumpWidget(host(MushafPagesPage(
        mushaf: mushaf,
        pages: pages,
        initialPage: 3,
      )));
      await tester.pump();
      expect(find.byIcon(Icons.bookmark), findsOneWidget);
    });
  });
}

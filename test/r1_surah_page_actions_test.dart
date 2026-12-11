// R1-٢ (١١ ديسمبر ٢٠٢٦): شاشة قراءة السورة كانت عنوانًا وزر رجوع وبس.
// الاختبار ده بيتأكد إن نفس إجراءات شاشة «صفحات» موجودة وشغالة: التفسير،
// العلامة المرجعية، تكبير/تصغير الخط، النسخ، والمشاركة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  double verseFontSize(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text).first).style!.fontSize!;

  testWidgets('فيها تفسير وعلامة وتكبير ونسخ ومشاركة زي شاشة الصفحات',
      (tester) async {
    final fatiha = mushaf.surah(1)!;
    await tester.pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: fatiha, pages: pages)));
    await tester.pump();

    // الإجراءات الظاهرة على الشريط.
    expect(find.byTooltip('التفسير'), findsOneWidget);
    expect(find.byTooltip('علامة مرجعية'), findsOneWidget);

    // قائمة الخيارات فيها نفس بنود شاشة الصفحات.
    await tester.tap(find.byTooltip('خيارات السورة'));
    await tester.pumpAndSettle();
    expect(find.text('تكبير الخط'), findsOneWidget);
    expect(find.text('تصغير الخط'), findsOneWidget);
    expect(find.text('نسخ نص السورة'), findsOneWidget);
    expect(find.text('مشاركة السورة'), findsOneWidget);

    final firstVerse = fatiha.index == 1 ? mushaf.verse(1, 1)!.uthmani : '';
    final before = verseFontSize(tester, firstVerse);

    await tester.tap(find.text('تكبير الخط').last);
    await tester.pumpAndSettle();
    expect(verseFontSize(tester, firstVerse), greaterThan(before));

    // الحجم بيتحفظ ويتقرأ تاني.
    final saved = (await SharedPreferences.getInstance())
        .getDouble('mushaf_font_scale');
    expect(saved, isNotNull);
    expect(saved!, greaterThan(1.0));
  });

  testWidgets('التفسير بيفتح ورقة فيها آيات السورة', (tester) async {
    await tester.pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: mushaf.surah(1)!, pages: pages)));
    await tester.pump();

    await tester.tap(find.byTooltip('التفسير'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // الورقة فيها آية الفاتحة الأولى.
    expect(find.textContaining(mushaf.verse(1, 1)!.uthmani, findRichText: true),
        findsWidgets);
  });

  testWidgets('العلامة المرجعية بتحفظ أول صفحة فيها السورة', (tester) async {
    await tester.pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: mushaf.surah(1)!, pages: pages)));
    await tester.pump();

    await tester.tap(find.byTooltip('علامة مرجعية'));
    await tester.pumpAndSettle();

    expect(find.textContaining('بقت في العلامات'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('mushaf_bookmarks'), contains('1'));
    // الأيقونة بقت معلّمة.
    expect(find.byTooltip('شيل العلامة'), findsOneWidget);
  });
}

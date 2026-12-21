// دوسة على آية في صفحات المصحف تفتح خياراتها، والآية اللي بتتقرا بتتعلَّم.
//
// طلب أحمد (١٢ ديسمبر): «دوسة على أي آية في صفحات المصحف تفتح خيارات —
// تشغيل الآية، تفسير، نسخ، مشاركة، حفظ» و«علامة على الآية اللي بتتقرا بلون
// بسيط». الشاشة بالصفحات كانت للقراءة بس من غير أي تفاعل مع الآية.
import 'package:flutter/gestures.dart';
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

  /// يدوّر على الـTextSpan اللي نصّه نص الآية جوه شجرة الـRichText.
  TextSpan? verseSpan(InlineSpan root, String text) {
    TextSpan? found;
    void walk(InlineSpan span) {
      if (found != null) return;
      if (span is TextSpan) {
        if (span.text == text) {
          found = span;
          return;
        }
        for (final child in span.children ?? const <InlineSpan>[]) {
          walk(child);
        }
      }
    }

    walk(root);
    return found;
  }

  testWidgets('كل آية في الصفحة عندها مستمع دوسة بيفتح خياراتها',
      (tester) async {
    await tester
        .pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    final fatiha = pages.page(1).verses.first;
    TextSpan? target;
    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      target = verseSpan(rich.text, fatiha.uthmani);
      if (target != null) break;
    }
    expect(target, isNotNull,
        reason: 'نص الآية لازم يكون موجود في الصفحة كـspan');
    final recognizer = target!.recognizer;
    expect(recognizer, isA<TapGestureRecognizer>(),
        reason: 'الدوس على الآية لازم يفتح خياراتها');

    // الضغط على المستمع = اللي الإطار بيعمله لما المستخدم يدوس.
    (recognizer! as TapGestureRecognizer).onTap!();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // الخيارات الخمسة اللي طلبها.
    expect(find.text('تشغيل الآية'), findsOneWidget);
    expect(find.text('تفسير'), findsOneWidget);
    expect(find.text('نسخ'), findsOneWidget);
    expect(find.text('مشاركة'), findsOneWidget);
    expect(find.text('حفظ'), findsOneWidget);
  });

  // ٢١ ديسمبر ٢٠٢٦ — الـANR: المستمعات كانت بتتعمل من جديد في كل بناء،
  // والبناء بيتكرر مع كل كلمة في وضع كلمة-كلمة، فبتتراكم آلاف المستمعات في
  // ساحة الإيماءات لحد ما الدوسة تستنى ٥ ثواني (Input dispatching timed out).
  testWidgets('تكرار البناء (تحديث الكلمة) مبيزوّدش مستمعات الدوس',
      (tester) async {
    await tester
        .pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    // النوع الخاص عن قصد (شوف `debugState`) — بنوصله بالاستنتاج.
    final state = MushafPagesPage.debugState! as dynamic;
    final before = state.debugRecognizerCount as int;
    expect(before, greaterThan(0));

    for (var i = 0; i < 40; i++) {
      state.debugSetPlayingWord((i % 5) + 1);
      await tester.pump();
    }

    expect(state.debugRecognizerCount, before,
        reason: 'كل كلمة كانت بتضيف مستمع لكل آية — العدد لازم يفضل ثابت');
  });

  // البوابة التانية: المستمع المعاد استخدامه لازم يبقى **مفتاحه هو الآية
  // نفسها** (surah:ayah) — آية واحدة لكل مفتاح، ومفيش تكرار ولا زيادة مع
  // تكرار البناء. كده الدوس على آية بينفّذ على الآية اللي اتخزن عليها.
  testWidgets('مفتاح كل مستمع هو الآية نفسها، ومفيش تكرار بعد ٤٠ تحديث كلمة',
      (tester) async {
    await tester
        .pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    final state = MushafPagesPage.debugState! as dynamic;
    final before = (state.debugRecognizerKeys as List<String>).toList();
    expect(before, isNotEmpty);
    expect(before.toSet().length, before.length,
        reason: 'مفتاح مكرر = مستمعين لنفس الآية');

    for (var i = 0; i < 40; i++) {
      state.debugSetPlayingWord((i % 5) + 1);
      await tester.pump();
    }

    final after = (state.debugRecognizerKeys as List<String>).toList();
    expect(after..sort(), equals(before..sort()),
        reason: 'الآيات المخزّنة لازم تفضل هي هي بعد كل تحديثات الكلمة');

    // ومفتاح الآية ٧ موجود فعلًا — يعني الدوس عليها بيوصله.
    final fatiha7 = pages.page(1).verses[6];
    expect(after, contains('${fatiha7.surah}:${fatiha7.ayah}'));
  });
}

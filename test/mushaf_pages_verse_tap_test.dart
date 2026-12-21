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
  // والبناء بيتكرر مع كل كلمة في وضع كلمة-كلمة، فبتتراكم آلاف المستمعات
  // وتتخنق ساحة الإيماءات لحد ما الدوسة تستنى ٥ ثواني.
  //
  // البوابة: (١) العدد ما بيزيدش مع ٤٠ تحديث كلمة، (٢) مفتاح كل مستمع هو
  // الآية نفسها (surah:ayah) — فالدوس بينفّذ على الآية اللي اتخزن عليها.
  testWidgets('تحديث الكلمة ٤٠ مرة مبيزوّدش المستمعات، وكل مستمع مفتاحه آيته',
      (tester) async {
    await tester
        .pumpWidget(host(MushafPagesPage(mushaf: mushaf, pages: pages)));
    await tester.pump();

    final probe = debugRecognizerProbe;
    expect(probe, isNotNull, reason: 'الصفحة لازم تكون اتبنت');
    final before = probe!();
    expect(before.count, greaterThan(0));
    expect(before.keys.toSet().length, before.keys.length,
        reason: 'مفتاح مكرر = أكتر من مستمع لنفس الآية');

    final state = MushafPagesPage.debugState! as dynamic;
    for (var i = 0; i < 40; i++) {
      state.debugSetPlayingWord((i % 5) + 1);
      await tester.pump();
    }

    final after = probe();
    expect(after.count, before.count,
        reason: 'كل كلمة كانت بتضيف مستمع لكل آية — العدد لازم يفضل ثابت');
    expect(after.keys.toSet(), equals(before.keys.toSet()),
        reason: 'نفس الآيات، نفس المستمعات');

    final fatiha7 = pages.page(1).verses[6];
    expect(after.keys, contains('${fatiha7.surah}:${fatiha7.ayah}'),
        reason: 'الدوس على الآية ٧ لازم يوصل لمستمعها');
  });

  // ٢١ ديسمبر ٢٠٢٦ — **قياس حمل الـmain isolate في مسار الكلمة.**
  //
  // الـANR على الجهاز: خيط main واقف في FlutterJNI.handlePlatformMessage
  // (Dart مشغول)، والإطار الواحد ٤٩٥٠ms من أول ٥ ثواني تلاوة. السؤال: كام
  // بياخد rebuild واحد لتحديث الكلمة؟ الرقم ده هو اللي يحدد إذا كان مسار
  // الكلمة هو الخانق ولا لأ.
  //
  // ملاحظة: رقم الـCI مش رقم المحاكي — المطلوب **الترتيب** (مللي أمper
  // مقابل مئات) مش المقارنة الحرفية.
  testWidgets('قياس: زمن rebuild واحد لتحديث الكلمة — على أطول صفحة', (tester) async {
    // **أطول صفحة في المصحف، مش fixture صغير.** لو قسنا على صفحة قصيرة
    // التحسين هيبان رائع والصفحة الحقيقية هتفضل بتقع.
    var longest = 1;
    var longestChars = 0;
    for (var i = 1; i <= 604; i++) {
      final chars = pages
          .page(i)
          .verses
          .fold<int>(0, (sum, v) => sum + v.uthmani.length);
      if (chars > longestChars) {
        longestChars = chars;
        longest = i;
      }
    }
    // ignore: avoid_print
    print('longest_page=$longest chars=$longestChars');

    await tester.pumpWidget(host(MushafPagesPage(
      mushaf: mushaf,
      pages: pages,
      initialPage: longest,
    )));
    await tester.pump();

    final state = MushafPagesPage.debugState! as dynamic;
    // **لازم آية معلَّمة**: من غيرها `_verseText` بيرجّع النص الثابت ومفيش
    // ValueListenableBuilder، فتحديث الكلمة مبيعملش rebuild خالص — والقياس
    // بيطلع ٠٫٠٥ms وهو مش بيقيس حاجة.
    final first = pages.page(longest).verses.first;
    state.debugSetPlayingVerse((surah: first.surah, ayah: first.ayah));
    await tester.pump();

    // تسخين: أول بناء مش داخل القياس.
    state.debugSetPlayingWord(1);
    await tester.pump();

    const ticks = 20;
    final sw = Stopwatch()..start();
    for (var i = 0; i < ticks; i++) {
      state.debugSetPlayingWord((i % 6) + 1);
      await tester.pump();
    }
    sw.stop();

    final perTickMs = sw.elapsedMicroseconds / 1000 / ticks;
    // ignore: avoid_print
    print('word_tick_build_ms=${perTickMs.toStringAsFixed(2)}');
    expect(perTickMs, lessThan(120),
        reason: 'تحديث الكلمة لازم يبقى رخيص — التلاوة بتحدّث كل ~٢٠٠ms');
  });
}

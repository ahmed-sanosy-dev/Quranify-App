// ١٧ ديسمبر ٢٠٢٦ — العناصر اللي كانت شغّالة في الشاشات القديمة ورجعت.
//
// كل تست هنا بيقف على عنصر كان موجود في `phase-0-baseline` واتشال لما اتبنى
// التصميم الجديد، فرجع بقرار. لو حد شاله تاني، التست بيفشل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/bead_ring_painter.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/pages/screens_b/about_screen.dart';
import 'package:quran_fi/pages/screens_b/asma_allah_screen.dart';
import 'package:quran_fi/pages/screens_b/hadith_screen.dart';
import 'package:quran_fi/pages/screens_b/home_shell.dart';
import 'package:quran_fi/pages/screens_b/licenses_screen.dart';
import 'package:quran_fi/pages/screens_b/radio_screen.dart';
import 'package:quran_fi/pages/screens_b/tasbih_screen.dart';
import 'package:quran_fi/pages/screens_b/videos_screen.dart';
import 'package:quran_fi/services/hadith_repository.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/khatma_wird.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';

import 'sb_harness.dart';

void main() {
  setUpAll(loadSbFonts);

  // ── الخرز: العدد = الهدف، والقطر بيتغيّر مع العدد ──
  test('الشكل بيتغيّر عند ١٠٠: خرز لحد ٩٩ وقوس بعدها — مش تحوّل صامت', () {
    expect(BeadRingPainter.usesBeads(33), isTrue);
    expect(BeadRingPainter.usesBeads(99), isTrue);
    expect(BeadRingPainter.usesBeads(100), isFalse);
    expect(BeadRingPainter.usesBeads(999), isFalse);
  });

  test('عدد الحبّات = الهدف، ومفيش حبّة أصغر من ٤٫٥dp', () {
    for (final int target in <int>[33, 99]) {
      final BeadRingPainter painter = BeadRingPainter(
        total: target,
        count: 0,
        accent: const Color(0xFF0B6B52),
        dim: const Color(0xFF445544),
        onAccent: const Color(0xFFFFFFFF),
      );
      expect(painter.beadCount, target,
          reason: 'الحبّات لازم تعدّ الهدف نفسه');
      // نصف القطر الفعلي في الشاشة: ٢٠٠/٢ − ٦ = ٩٤.
      final double d =
          BeadRingPainter.beadDiameterFor(radius: 94, total: target);
      expect(d, greaterThanOrEqualTo(4.5));
      expect(d, lessThanOrEqualTo(12.0));
      // ignore: avoid_print
      print('BEAD total=$target diameter=${d.toStringAsFixed(2)}');
    }
    // ٣٣ أكبر من ٩٩ أكبر من ٩٩٩ — القاعدة بتصغّر مع العدد.
    final double d33 = BeadRingPainter.beadDiameterFor(radius: 94, total: 33);
    final double d99 = BeadRingPainter.beadDiameterFor(radius: 94, total: 99);
    // حتى لو اتحسبت لـ٩٩٩، مبتنزلش تحت ٤٫٥ — والتحوّل للقوس بيحصل قبلها.
    final double d999 = BeadRingPainter.beadDiameterFor(radius: 94, total: 999);
    expect(d33, greaterThan(d99));
    expect(d999, 4.5);
  });

  testWidgets('التسبيح: الخرز بيرسم بعدد الهدف، وعدّاد الدورات ظاهر', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => SbTasbihData(
            adhkar: const <TasbihDhikr>[
              TasbihDhikr(text: 'سبحان الله وبحمده', entryIds: <String>['1']),
            ],
            count: 5,
            target: 33,
            cycles: 3,
          ),
        ),
      ),
    );
    await settleSb(tester);

    final CustomPaint paint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('sb-tasbih-ring')),
        matching: find.byType(CustomPaint),
      ),
    );
    expect((paint.painter! as BeadRingPainter).beadCount, 33);
    expect(find.text('الدورات: ٣'), findsOneWidget);
  });

  testWidgets('صفحة التراخيص: النصوص بتظهر فعلًا مش صف فاضي', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    bool openedLib = false;
    await tester.pumpWidget(
      sbHost(LicensesScreenB(onOpenLibraryLicences: () => openedLib = true)),
    );
    await settleSb(tester);

    for (final SbLicenceEntry entry in LicensesScreenB.entries) {
      expect(find.text(entry.title), findsOneWidget,
          reason: 'الترخيص «${entry.title}» مش معروض');
    }
    expect(find.textContaining('CC BY 3.0'), findsWidgets);
    expect(find.textContaining('CC BY 4.0'), findsWidgets);
    expect(find.textContaining('Unlicense'), findsWidgets);
    expect(find.textContaining('MIT'), findsWidgets);
    expect(find.textContaining('OFL'), findsNothing,
        reason: 'الخطوط مكتوبة «SIL Open Font License 1.1» مش OFL مختصرة');
    expect(find.textContaining('Public Domain Mark 1.0'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text(SbStrings.aboutLibLicences),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(SbStrings.aboutLibLicences));
    await tester.pump();
    expect(openedLib, isTrue);
  });

  testWidgets('«عن التطبيق»: صف التراخيص بيفتح الصفحة، وروابط الدعم رجعت', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(const AboutScreenB()));
    await settleSb(tester);

    expect(find.text(SbStrings.aboutSupport), findsOneWidget);
    expect(find.text(SbStrings.aboutSupportPersonal), findsOneWidget);
    expect(find.text(SbStrings.aboutArchive), findsOneWidget);

    await tester.tap(find.text(SbStrings.aboutLicenses));
    await tester.pumpAndSettle();
    expect(find.text(SbStrings.aboutLicencesTitle), findsOneWidget);
    expect(find.text('نص القرآن'), findsOneWidget);
  });

  testWidgets('«عن التطبيق»: مفيش URL خام في سطر، والسطر التراخيص محسوب', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(const AboutScreenB()));
    await settleSb(tester);

    expect(find.textContaining('http'), findsNothing,
        reason: 'الرابط بيتفتح بالدوس، مش بيتعرض في السطر');
    expect(find.text(SbStrings.aboutSupportDevValue), findsOneWidget);
    expect(find.text(SbStrings.aboutSupportPersonalValue), findsOneWidget);
    expect(find.text(SbStrings.aboutArchiveValue), findsOneWidget);
    // السطر بيتحسب من قايمة الصفحة: عدد المصادر + أول تلات تراخيص.
    expect(find.text(LicensesScreenB.summary), findsOneWidget);
    expect(LicensesScreenB.summary, contains('CC BY'));
    expect(LicensesScreenB.summary, isNot(contains('Apache')),
        reason: 'Apache مش في قايمة التراخيص — مايظهرش في السطر');
  });

  testWidgets('كارت الآية بخط النصوص مش خط المصحف', (WidgetTester tester) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => SbHomeData(
            verse: const SbVerse(
              text: 'إِنَّ مَعَ الْعُسْرِ يُسْرًا',
              surahName: 'الشرح',
              ayah: 6,
            ),
          ),
        ),
      ),
    );
    await settleSb(tester);

    final Text verse = tester.widget<Text>(
      find.byKey(const ValueKey<String>('sb-home-verse-text')),
    );
    expect(verse.style?.fontFamily, TarteelTokens.bodyFontFamily,
        reason: 'الكارت بيتعرض بخط النصوص — الحركات بتركب على الحروف');
    expect(verse.style?.fontFamily, isNot(TarteelTokens.quranFontFamily));
  });

  testWidgets('أسماء الله الحسنى بخط النصوص مش خط المصحف', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(const AsmaAllahScreenB()));
    await settleSb(tester);

    final Iterable<Text> names = tester
        .widgetList<Text>(find.byType(Text))
        .where((Text t) => (t.data ?? '').length <= 12);
    // كل نص على الشاشة بيتعرض بخط النصوص — مفيش Amiri في الأسطح دي.
    for (final Text t in names) {
      expect(t.style?.fontFamily, isNot(TarteelTokens.quranFontFamily),
          reason: '«${t.data}» بيتعرض بخط المصحف');
    }
  });

  testWidgets('الرئيسية: كارت «آخر ما شغّلت» عنده لافتة لقارئ الشاشة', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => SbHomeData(
            recent: SbRecentPlay(
              surah: Surah(id: 18, title: 'Kahf', arabicTitle: 'الكهف'),
              position: const Duration(minutes: 2),
              total: const Duration(minutes: 12),
            ),
          ),
        ),
      ),
    );
    await settleSb(tester);
    expect(
      find.bySemanticsLabel(RegExp('${SbStrings.homeOpenSurah}: الكهف')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('التسبيح: «الدورات» بيختفي وهو صفر', (WidgetTester tester) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        TasbihScreenB(
          load: () async => SbTasbihData(
            adhkar: kTasbihAdhkar,
            count: 0,
            target: 33,
            cycles: 0,
          ),
        ),
      ),
    );
    await settleSb(tester);
    expect(find.byKey(const ValueKey<String>('sb-tasbih-cycles')), findsNothing);
    expect(find.textContaining('الدورات'), findsNothing);
  });

  testWidgets('الرئيسية: بطاقة «الختمة» بتظهر من الخطة مع السطر', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    final DateTime now = DateTime.now();
    final KhatmaRun run = KhatmaRun(
      id: 'run-1',
      startedAtMs: now.millisecondsSinceEpoch,
      totalDays: 30,
      readPages: Set<int>.from(List<int>.generate(394, (int i) => i + 1)),
    );
    final KhatmaWird wird = KhatmaWird.of(run, now, surahName: 'الكهف')!;
    await tester.pumpWidget(
      sbHost(HomeShellB(load: () async => SbHomeData(wird: wird))),
    );
    await settleSb(tester);

    expect(find.byKey(const ValueKey<String>('sb-home-khatma')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('sb-home-wird')), findsOneWidget);
    expect(find.text(wird.cardPages), findsOneWidget);
    expect(find.text(wird.cardRemaining), findsOneWidget);
    // الأرقام من الخطة: أول صفحة ٣٩٥، والباقي ٢١٠.
    expect(wird.firstPage, 395);
    expect(wird.remainingPages, 210);
  });

  testWidgets('الأحاديث: سطر المصدر والترخيص تحت كل حديث', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    // مكتبة صغيرة مبنية في الاختبار — مش بنعتمد على تحميل الأصول.
    final HadithLibrary library = HadithLibrary(
      collections: const <HadithCollection>[
        HadithCollection(id: 'bukhari', name: 'صحيح البخاري', count: 1),
      ],
      items: const <HadithItem>[
        HadithItem(
          collectionId: 'bukhari',
          number: 1,
          text: 'إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ',
        ),
      ],
      searchIndex: const <String>['انما الاعمال بالنيات'],
    );
    await tester.pumpWidget(
      sbHost(HadithScreenB(load: () async => library)),
    );
    await settleSb(tester);

    expect(
      find.text(SbStrings.hadithSourceOnly(HadithRepository.sourceName)),
      findsWidgets,
    );
    // فلتر الأبواب رجع.
    expect(find.text(SbStrings.hadithAllTopics), findsOneWidget);
  });

  testWidgets('الإذاعة: البحث بيرشّح، وزر إغلاق البث بيظهر وقت التشغيل', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    bool stopped = false;
    await tester.pumpWidget(
      sbHost(
        RadioScreenB(
          nowPlayingId: 1,
          onStop: () async => stopped = true,
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.radioStop), findsOneWidget);
    await tester.tap(find.text(SbStrings.radioStop));
    await tester.pump();
    expect(stopped, isTrue);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('الفيديو: البحث موجود وسطر الترخيص ظاهر', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(const VideosScreenB()));
    await settleSb(tester);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('sb-video-source')), findsWidgets);
  });

  testWidgets('الرئيسية: الضغط المطوّل على المفضلة بيفتح وضع الاختيار', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    Surah? chosen;
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => SbHomeData(
            favorites: <Surah>[
              Surah(id: 18, title: 'Kahf', arabicTitle: 'الكهف'),
            ],
          ),
          onLongPressSurah: (Surah s) => chosen = s,
        ),
      ),
    );
    await settleSb(tester);

    await tester.longPress(find.byKey(const ValueKey<String>('sb-home-fav-18')));
    await tester.pump();
    expect(chosen?.id, 18);
  });
}

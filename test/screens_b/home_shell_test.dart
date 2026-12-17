import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/pages/screens_b/home_shell.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';

import 'sb_harness.dart';

Surah surah(int id, String arabic) => Surah(
      id: id,
      title: 'Surah $id',
      arabicTitle: arabic,
      revelationPlace: 'makkah',
      versesCount: 7,
    );

const SbVerse _verse = SbVerse(
  text: 'إِنَّ مَعَ الْعُسْرِ يُسْرًا',
  surahName: 'الشرح',
  ayah: 6,
);

SbHomeData full() => SbHomeData(
      recent: SbRecentPlay(
        surah: surah(18, 'الكهف'),
        position: const Duration(minutes: 2, seconds: 14),
        total: const Duration(minutes: 12, seconds: 5),
      ),
      favorites: <Surah>[
        surah(18, 'الكهف'),
        surah(36, 'يس'),
        surah(55, 'الرحمن'),
      ],
      verse: _verse,
    );

void main() {
  setUpAll(loadSbFonts);

  testWidgets('تحميل: سكيلتون والمحتوى مش ظاهر', (WidgetTester tester) async {
    sizeSb(tester);
    final Completer<SbHomeData> pending = Completer<SbHomeData>();
    await tester.pumpWidget(sbHost(HomeShellB(load: () => pending.future)));
    await settleSb(tester);

    expect(find.text(SbStrings.homeGreeting), findsOneWidget);
    expect(find.text(SbStrings.homeRecent), findsNothing);
    // الشريط مكوّن موجود وبيظهر في كل الحالات.
    expect(find.byType(TarteelBottomNav), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/shell_loading.png'),
    );
  });

  testWidgets('فاضي: مفيش سجل ولا مفضلة — عمل واحد', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => const SbHomeData(),
          onOpenMushaf: () {},
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.homeEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.homeEmptyAction), findsOneWidget);
    expect(find.byType(TarteelBottomNav), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/shell_empty.png'),
    );
  });

  testWidgets('خطأ: السجل مش مقروء — المحفوظ ما بيضيعش', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () => Future<SbHomeData>.error(StateError('boom')),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.homeErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.retry), findsOneWidget);
    expect(find.byType(TarteelBottomNav), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/shell_error.png'),
    );
  });

  testWidgets('نص طويل: اسم سورة طويل بيتقص، مفيش فيضان', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => SbHomeData(
            recent: SbRecentPlay(
              surah: surah(18, 'الكهف — تلاوة مرتّلة كاملة من المسجد الحرام'),
              position: const Duration(minutes: 2, seconds: 14),
              total: const Duration(minutes: 12, seconds: 5),
            ),
            favorites: <Surah>[surah(55, 'الرحمن')],
            verse: _verse,
          ),
        ),
      ),
    );
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('المسجد الحرام'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/shell_longtext.png'),
    );
  });

  testWidgets('محتوى: تحية · بحث · آخر ما شغّلت · مفضلة · آية اليوم', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(HomeShellB(load: () async => full())));
    await settleSb(tester);

    expect(find.text(SbStrings.homeTitle), findsOneWidget);
    expect(find.text(SbStrings.homeGreeting), findsOneWidget);
    expect(find.text(SbStrings.homeSearchHint), findsOneWidget);
    expect(find.text(SbStrings.homeRecent), findsOneWidget);
    expect(find.text(SbStrings.homeFavorites), findsOneWidget);
    // الموضع: رقم واحد لكل كمية.
    expect(find.text('٢:١٤ من ١٢:٠٥'), findsOneWidget);
    // آية اليوم بخط Amiri.
    expect(find.byKey(const ValueKey<String>('sb-home-verse')), findsOneWidget);
    expect(find.text('الشرح · الآية ٦'), findsOneWidget);
    expect(latinDigitTexts(tester), isEmpty);
    expect(smallTapTargets(tester), isEmpty);
    expect(find.byType(TarteelBottomNav), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/shell_ready.png'),
    );
  });

  testWidgets('الشريط بيبلّغ عن التبويب المختار', (WidgetTester tester) async {
    sizeSb(tester);
    int? selected;
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => full(),
          selectedIndex: 0,
          onSelected: (int index) => selected = index,
        ),
      ),
    );
    await settleSb(tester);

    await tester.tap(find.byKey(const ValueKey<String>('tarteel-nav-tab-qibla')));
    await tester.pump();
    expect(selected, 3);
  });

  testWidgets('الدوس على شريحة مفضلة بيفتح السورة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    Surah? opened;
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => full(),
          onOpenSurah: (Surah value) => opened = value,
        ),
      ),
    );
    await settleSb(tester);

    await tester.tap(find.byKey(const ValueKey<String>('sb-home-fav-36')));
    await tester.pump();
    expect(opened?.arabicTitle, 'يس');
  });

  testWidgets('مدخل البحث بيفتح البحث مش بيكتب', (WidgetTester tester) async {
    sizeSb(tester);
    int searches = 0;
    await tester.pumpWidget(
      sbHost(
        HomeShellB(
          load: () async => full(),
          onSearch: () => searches++,
        ),
      ),
    );
    await settleSb(tester);

    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text(SbStrings.homeSearchHint));
    await tester.pump();
    expect(searches, 1);
  });
}

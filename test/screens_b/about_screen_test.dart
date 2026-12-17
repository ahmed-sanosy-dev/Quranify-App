import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/about_screen.dart';

import 'sb_harness.dart';

const List<SbAboutRow> _rows = <SbAboutRow>[
  SbAboutRow(title: SbStrings.aboutLicenses, value: SbStrings.aboutLicensesValue),
  SbAboutRow(title: SbStrings.aboutFonts, value: SbStrings.aboutFontsValue),
  SbAboutRow(title: SbStrings.aboutPrivacy),
  SbAboutRow(title: SbStrings.aboutContact),
];

SbAboutContent content({String? version = '١٫٠٫١٢', List<SbAboutRow>? rows}) =>
    SbAboutContent(version: version, rows: rows ?? _rows);

void main() {
  setUpAll(loadSbFonts);

  testWidgets('تحميل: هيرو + سكيلتون الصفوف', (WidgetTester tester) async {
    sizeSb(tester);
    final Completer<SbAboutContent> pending = Completer<SbAboutContent>();
    await tester.pumpWidget(sbHost(AboutScreenB(load: () => pending.future)));
    await settleSb(tester);

    expect(find.text(SbStrings.aboutLoadingSubtitle), findsOneWidget);
    expect(find.text(SbStrings.aboutLicenses), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/about_loading.png'),
    );
  });

  testWidgets('فاضي: مفيش صفوف — سبب + إعادة القراءة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        AboutScreenB(
          version: '١٫٠٫١٢',
          load: () async => content(rows: <SbAboutRow>[]),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.aboutEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.aboutEmptyAction), findsOneWidget);
    // الإصدار فضل ظاهر: الخطأ ما بيمحيش حاجة صحيحة.
    expect(find.text('الإصدار ١٫٠٫١٢'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/about_empty.png'),
    );
  });

  testWidgets('خطأ: بيسمّي اللي فشل (ملفات التراخيص)', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        AboutScreenB(
          version: '١٫٠٫١٢',
          load: () => Future<SbAboutContent>.error(StateError('boom')),
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.aboutErrorSubtitle), findsOneWidget);
    expect(find.text(SbStrings.aboutErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.retry), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/about_error.png'),
    );
  });

  testWidgets('نص طويل: قيمة صف طويلة بتقص في سطر', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        AboutScreenB(
          version: '١٫٠٫١٢',
          load: () async => content(
            rows: <SbAboutRow>[
              const SbAboutRow(
                title: SbStrings.aboutFonts,
                value: 'Cairo · Amiri Regular/Bold · Noto Kufi Arabic · '
                    'IBM Plex Sans Arabic Regular/Medium/SemiBold',
              ),
              const SbAboutRow(title: SbStrings.aboutPrivacy),
            ],
          ),
        ),
      ),
    );
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('IBM Plex'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/about_longtext.png'),
    );
  });

  testWidgets('محتوى: الإصدار مرة واحدة والصفوف الأربعة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(AboutScreenB(version: '١٫٠٫١٢', load: () async => content())),
    );
    await settleSb(tester);

    expect(find.text('الإصدار ١٫٠٫١٢'), findsOneWidget);
    expect(find.text(SbStrings.aboutLicenses), findsOneWidget);
    expect(find.text(SbStrings.aboutFonts), findsOneWidget);
    expect(find.text(SbStrings.aboutPrivacy), findsOneWidget);
    expect(find.text(SbStrings.aboutContact), findsOneWidget);
    expect(latinDigitTexts(tester), isEmpty);
    expect(smallTapTargets(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/about_ready.png'),
    );
  });

  testWidgets('الإصدار مش مكتوب في الكود: لو مش ممرَّر مش بيظهر', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(AboutScreenB(load: () async => content(version: null))),
    );
    await settleSb(tester);

    expect(find.byKey(const ValueKey<String>('sb-about-version')), findsNothing);
    // وباقي الشاشة شغالة.
    expect(find.text(SbStrings.aboutLicenses), findsOneWidget);
  });

  testWidgets('الصفوف بتنادي إجراءها', (WidgetTester tester) async {
    sizeSb(tester);
    int taps = 0;
    await tester.pumpWidget(
      sbHost(
        AboutScreenB(
          version: '١٫٠٫١٢',
          load: () async => content(),
          onOpenPrivacy: () => taps++,
        ),
      ),
    );
    await settleSb(tester);

    await tester.tap(find.text(SbStrings.aboutPrivacy));
    await tester.pump();
    expect(taps, 1);
  });
}

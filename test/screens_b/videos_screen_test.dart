import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/videos_screen.dart';

import 'sb_harness.dart';

const List<TilawaVideo> _videos = <TilawaVideo>[
  TilawaVideo(18, 'الكهف', 'https://example.invalid/18.mp4', 1455),
  TilawaVideo(55, 'الرحمن', 'https://example.invalid/55.mp4', 1120),
  TilawaVideo(67, 'الملك', 'https://example.invalid/67.mp4', 725),
];

void main() {
  setUpAll(loadSbFonts);

  testWidgets('تحميل: سكيلتون بنفس مقاس البطاقة', (WidgetTester tester) async {
    sizeSb(tester);
    final Completer<List<TilawaVideo>> pending =
        Completer<List<TilawaVideo>>();
    await tester.pumpWidget(sbHost(VideosScreenB(load: () => pending.future)));
    await settleSb(tester);

    expect(find.text(SbStrings.videosLoadingSubtitle), findsOneWidget);
    expect(find.textContaining('سورة الكهف'), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/videos_loading.png'),
    );
  });

  testWidgets('فاضي: سبب + عمل واحد', (WidgetTester tester) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        VideosScreenB(
          load: () async => <TilawaVideo>[],
          onOpenMushaf: () {},
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.videosEmptySubtitle), findsOneWidget);
    expect(find.text(SbStrings.videosEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.videosEmptyAction), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/videos_empty.png'),
    );
  });

  testWidgets('خطأ: بيسمّي اللي فشل + إعادة المحاولة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        VideosScreenB(
          load: () => Future<List<TilawaVideo>>.error(StateError('boom')),
          onDownload: () {},
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.videosErrorSubtitle), findsOneWidget);
    expect(find.text(SbStrings.videosErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.videosDownload), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/videos_error.png'),
    );
  });

  testWidgets('نص طويل: اسم السورة والقارئ بيتقصّوا، مفيش فيضان', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    const List<TilawaVideo> long = <TilawaVideo>[
      TilawaVideo(
        18,
        'الكهف — تلاوة مرتّلة كاملة من المسجد الحرام بمقام الصبا',
        'https://example.invalid/18.mp4',
        1455,
      ),
    ];
    await tester.pumpWidget(sbHost(VideosScreenB(load: () async => long)));
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('بمقام الصبا'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/videos_longtext.png'),
    );
  });

  testWidgets('محتوى: العدّ مرة واحدة، والمدة بأرقام عربية', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(sbHost(VideosScreenB(load: () async => _videos)));
    await settleSb(tester);

    expect(find.text('٣ مقاطع · تلاوات كاملة'), findsOneWidget);
    // ١٤٥٥ ثانية = ٢٤:١٥
    expect(find.text('٢٤:١٥'), findsOneWidget);
    expect(latinDigitTexts(tester), isEmpty);
    expect(smallTapTargets(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/videos_ready.png'),
    );
  });

  testWidgets('الدوس على البطاقة بيفتح التلاوة', (WidgetTester tester) async {
    sizeSb(tester);
    final List<TilawaVideo> opened = <TilawaVideo>[];
    await tester.pumpWidget(
      sbHost(
        VideosScreenB(
          load: () async => _videos,
          onOpen: opened.add,
        ),
      ),
    );
    await settleSb(tester);

    await tester.tap(find.text('سورة الرحمن كاملة'));
    await tester.pump();
    expect(opened.single.surahNumber, 55);
  });
}

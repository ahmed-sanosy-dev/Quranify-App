import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/radio_stations.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/radio_screen.dart';

import 'sb_harness.dart';

const List<RadioStation> _stations = <RadioStation>[
  RadioStation(1, 'إذاعة القرآن الكريم', 'https://example.invalid/1'),
  RadioStation(2, 'إذاعة السنة النبوية', 'https://example.invalid/2'),
  RadioStation(3, 'إذاعة التلاوات', 'https://example.invalid/3'),
  RadioStation(4, 'إذاعة الأدعية', 'https://example.invalid/4'),
];

void main() {
  setUpAll(loadSbFonts);

  testWidgets('الحالة الأولى: تحميل — سكيلتون بنفس تخطيط القايمة', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    final Completer<List<RadioStation>> pending =
        Completer<List<RadioStation>>();
    await tester.pumpWidget(
      sbHost(RadioScreenB(load: () => pending.future)),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.radioLoadingSubtitle), findsOneWidget);
    expect(find.text('إذاعة القرآن الكريم'), findsNothing);
    // الحالة الفاضية مش معروضة مكان التحميل.
    expect(find.text(SbStrings.radioEmptyTitle), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/radio_loading.png'),
    );
  });

  testWidgets('الحالة الثانية: فاضي — سبب وعمل واحد', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(RadioScreenB(load: () async => <RadioStation>[])),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.radioEmptySubtitle), findsOneWidget);
    expect(find.text(SbStrings.radioEmptyTitle), findsOneWidget);
    expect(find.text(SbStrings.retry), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/radio_empty.png'),
    );
  });

  testWidgets('الحالة الثالثة: خطأ — بيسمّي اللي فشل، وزرار واحد + بديل', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        RadioScreenB(
          load: () => Future<List<RadioStation>>.error(StateError('boom')),
          onOtherStation: () {},
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.radioErrorSubtitle), findsOneWidget);
    expect(find.text(SbStrings.radioErrorTitle), findsOneWidget);
    expect(find.text(SbStrings.retry), findsOneWidget);
    expect(find.text(SbStrings.radioOtherStation), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/radio_error.png'),
    );
  });

  testWidgets('الحالة الرابعة: نص طويل — سطر الوصف بيتقص، مفيش فيضان', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    const List<RadioStation> long = <RadioStation>[
      RadioStation(
        1,
        'إذاعة القرآن الكريم — القاهرة — بث مباشر على مدار الساعة بتلاوات متجددة '
        'من مشاهير القرّاء في العالم الإسلامي',
        'https://example.invalid/1',
      ),
      RadioStation(2, 'إذاعة السنة النبوية', 'https://example.invalid/2'),
    ];
    await tester.pumpWidget(
      sbHost(RadioScreenB(load: () async => long)),
    );
    await settleSb(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining('مشاهير القرّاء'), findsOneWidget);
    expect(smallTapTargets(tester), isEmpty);
    expect(latinDigitTexts(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/radio_longtext.png'),
    );
  });

  testWidgets('محتوى: العدّ في سطر واحد، والصفر اللاتيني ممنوع', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(RadioScreenB(load: () async => _stations)),
    );
    await settleSb(tester);

    // الوحدة ملتصقة برقمها في نص واحد.
    expect(find.text('٤ محطات · بث مباشر'), findsOneWidget);
    // الرقم مش مكرر في مكان تاني.
    expect(find.textContaining('٤'), findsOneWidget);
    expect(latinDigitTexts(tester), isEmpty);
    expect(smallTapTargets(tester), isEmpty);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/radio_ready.png'),
    );
  });

  testWidgets('الدوس على الصف بيشغّل المحطة، والصف كله هو الهدف', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    final List<RadioStation> played = <RadioStation>[];
    await tester.pumpWidget(
      sbHost(
        RadioScreenB(
          load: () async => _stations,
          onPlay: (RadioStation station) async => played.add(station),
        ),
      ),
    );
    await settleSb(tester);

    final Finder row = find.byKey(const ValueKey<String>('sb-radio-3'));
    expect(row, findsOneWidget);
    // ارتفاع الصف فوق ٤٨ رغم إن القرص ٤٠ — الهدف الصف مش القرص.
    expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
    await tester.tap(row);
    await tester.pump();
    expect(played.single.name, 'إذاعة التلاوات');
  });

  testWidgets('إعادة المحاولة بتعيد التحميل من الأول', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    int calls = 0;
    await tester.pumpWidget(
      sbHost(
        RadioScreenB(
          load: () async {
            calls++;
            if (calls == 1) throw StateError('first');
            return _stations;
          },
        ),
      ),
    );
    await settleSb(tester);
    expect(find.text(SbStrings.radioErrorTitle), findsOneWidget);

    await tester.tap(find.text(SbStrings.retry));
    await settleSb(tester);

    expect(calls, 2);
    expect(find.text(SbStrings.radioErrorTitle), findsNothing);
    expect(find.text('إذاعة القرآن الكريم'), findsOneWidget);
  });

  testWidgets('المحطة الشغّالة بتتلوّن، والخامل باهت مش نص رمادي', (
    WidgetTester tester,
  ) async {
    sizeSb(tester);
    await tester.pumpWidget(
      sbHost(
        RadioScreenB(
          load: () async => _stations,
          onPlay: (RadioStation station) async {},
          nowPlayingId: 2,
        ),
      ),
    );
    await settleSb(tester);

    expect(find.text(SbStrings.radioPlaying), findsOneWidget);
    expect(find.text(SbStrings.radioLive), findsNWidgets(3));
  });
}

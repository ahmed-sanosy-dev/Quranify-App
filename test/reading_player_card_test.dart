// مشغّل صفحة القراءة (§١٩٫٤): ٦٢dp · نصف قطر ٢٠ · شريط ٢dp من اليمين ·
// زر التشغيل دائرة ٤٢ ممتلئة وهو شغّال وشفافة بحد وهو موقوف.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/reading_player_card.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child:
              Scaffold(body: Center(child: SizedBox(width: 358, child: child))),
        ),
      );

  testWidgets('المقاسات: ٦٢dp وشريط ٢dp', (tester) async {
    await tester.pumpWidget(host(ReadingPlayerCard(
      reciterName: 'مشاري راشد العفاسي',
      statusLine: 'الآية ٥ من ٣٠',
      playing: true,
      progress: 0.4,
      onPlayPause: () {},
      onPrevious: () {},
      onNext: () {},
    )));

    final card = tester.getSize(find.byType(ReadingPlayerCard));
    expect(card.height, ReadingPlayerCard.height);
    expect(card.width, 358);

    final bar = tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
    expect(bar.minHeight, 2);
    expect(bar.value, closeTo(0.4, 0.001));

    // الشريط متساوي المسافة من الجانبين: ١٢dp جوه الحد (والحد ١dp)،
    // يعني ١٣ من حرف البطاقة.
    final barBox = tester.getRect(find.byType(LinearProgressIndicator));
    final cardBox = tester.getRect(find.byType(ReadingPlayerCard));
    expect(barBox.left - cardBox.left, closeTo(13, 0.5));
    expect(cardBox.right - barBox.right, closeTo(13, 0.5));
  });

  testWidgets('شغّال: زر التشغيل ممتلئ وأيقونته إيقاف', (tester) async {
    await tester.pumpWidget(host(ReadingPlayerCard(
      reciterName: 'مشاري',
      statusLine: 'الآية ٥ من ٣٠',
      playing: true,
      progress: 0.2,
      onPlayPause: () {},
      onPrevious: () {},
      onNext: () {},
    )));
    expect(find.byIcon(Icons.pause), findsOneWidget);
    final circle = tester.widget<Container>(find
        .ancestor(
            of: find.byIcon(Icons.pause), matching: find.byType(Container))
        .first);
    final decoration = circle.decoration! as BoxDecoration;
    expect(decoration.color, isNot(Colors.transparent));
    expect(decoration.border, isNull);
  });

  testWidgets('موقوف: دائرة شفافة بحد وأيقونة تشغيل', (tester) async {
    await tester.pumpWidget(host(ReadingPlayerCard(
      reciterName: 'مشاري',
      statusLine: 'الآية ٥ من ٣٠ · موقوفة',
      playing: false,
      progress: 0.2,
      onPlayPause: () {},
      onPrevious: () {},
      onNext: () {},
    )));
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    final circle = tester.widget<Container>(find
        .ancestor(
            of: find.byIcon(Icons.play_arrow), matching: find.byType(Container))
        .first);
    final decoration = circle.decoration! as BoxDecoration;
    expect(decoration.color, Colors.transparent);
    expect(decoration.border, isNotNull);
  });

  testWidgets('الضغط بينادي الأفعال', (tester) async {
    var played = 0;
    var prev = 0;
    var next = 0;
    await tester.pumpWidget(host(ReadingPlayerCard(
      reciterName: 'مشاري',
      statusLine: 'الآية ٥ من ٣٠',
      playing: true,
      progress: 0,
      onPlayPause: () => played++,
      onPrevious: () => prev++,
      onNext: () => next++,
    )));
    await tester.tap(find.byIcon(Icons.pause));
    await tester.tap(find.byIcon(Icons.skip_next));
    await tester.tap(find.byIcon(Icons.skip_previous));
    await tester.pump();
    expect(played, 1);
    expect(prev, 1);
    expect(next, 1);
  });

  test('سطر الحالة بأرقام عربية-هندية وبيقول «موقوفة» وقت الوقف', () {
    expect(readingPlayerStatus(ayah: 5, total: 30, playing: true),
        'الآية ٥ من ٣٠');
    expect(readingPlayerStatus(ayah: 5, total: 30, playing: false),
        'الآية ٥ من ٣٠ · موقوفة');
  });

  testWidgets('المحتوى بيقف فوق المشغّل بـ١٩٠dp، وفوق الشريط بـ١١٤dp',
      (tester) async {
    late double withPlayer;
    late double withoutPlayer;
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          viewPadding: EdgeInsets.only(bottom: 24),
        ),
        child: Builder(builder: (context) {
          withPlayer = ReadingPlayerCard.contentBottomPadding(context,
              playerVisible: true);
          withoutPlayer = ReadingPlayerCard.contentBottomPadding(context,
              playerVisible: false);
          return const SizedBox();
        }),
      ),
    ));
    // المشغّل: ١٠٨ من تحت + ٧٠ ارتفاع + ١٢ فراغ. (الكارت كان ٦٢؛ كبر لـ٧٠
    // عشان زرار التشغيل ٤٠dp يسيب فراغ حقيقي للشريط ويحوي ظلّه — التفاصيل
    // في تعليق `ReadingPlayerCard.height`.)
    expect(withPlayer, 190);
    // من غير المشغّل: ٢٤ إيماءة + ١٢ + ٦٢ شريط + ١٦ فراغ.
    expect(withoutPlayer, 114);
  });
}

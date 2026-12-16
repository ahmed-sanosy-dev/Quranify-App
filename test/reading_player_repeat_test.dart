// زرار التكرار في المشغّل بيعرض الحالة الحقيقية من المشغّل الواحد.
//
// قبل كده التكرار كان عايش في صفحة، فمستحيل زرار في مشغّل يعرض حالة
// بتتصفّر أول ما تسيب الشاشة. الاختبار بيغطي التلات حالات (مقفول · ٣ · بلا
// نهاية) وبيتأكد إن الضغط بيرجّع للمشغّل نفسه.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/reading_player_card.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(body: child),
        ),
      );

  Widget card({required int times, VoidCallback? onRepeat}) => wrap(Center(
        child: SizedBox(
          width: 358,
          child: ReadingPlayerCard(
            reciterName: 'الحصري',
            statusLine: 'الآية ٥ من ٣٠',
            playing: false,
            progress: 0.2,
            onPlayPause: () {},
            onPrevious: () {},
            onNext: () {},
            repeatTimes: times,
            onRepeat: onRepeat ?? () {},
          ),
        ),
      ));

  test('تسمية الزرار لكل حالة', () {
    expect(_repeatLabel(0), '');
    expect(_repeatLabel(3), '٣');
    expect(_repeatLabel(10), '١٠');
    expect(_repeatLabel(-1), '∞');
  });

  testWidgets('التكرار مقفول: مفيش رقم، والزرار موجود', (tester) async {
    await tester.pumpWidget(card(times: 0));
    expect(find.byIcon(Icons.repeat), findsOneWidget);
    expect(find.text('٣'), findsNothing);
    expect(find.byTooltip('تكرار الآية'), findsOneWidget);
  });

  testWidgets('التكرار ٣ ظاهر على الزرار', (tester) async {
    await tester.pumpWidget(card(times: 3));
    expect(find.text('٣'), findsOneWidget,
        reason: 'المستخدم لازم يشوف إن التكرار مفعّل');
    expect(find.byTooltip('تكرار الآية ٣ مرات'), findsOneWidget);
  });

  testWidgets('بلا نهاية بتظهر ∞', (tester) async {
    await tester.pumpWidget(card(times: -1));
    expect(find.text('∞'), findsOneWidget);
    expect(find.byTooltip('تكرار الآية بلا نهاية'), findsOneWidget);
  });

  testWidgets('الضغط بينادي المشغّل', (tester) async {
    var taps = 0;
    await tester.pumpWidget(card(times: 3, onRepeat: () => taps++));
    await tester.tap(find.byIcon(Icons.repeat));
    expect(taps, 1);
  });

  testWidgets('الشاشة ٣٩٠×٨٤٤ من غير فايض والعدّاد ظاهر', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(card(times: 3));
    expect(tester.takeException(), isNull);
    expect(find.text('الآية ٥ من ٣٠'), findsOneWidget);
  });
}

String _repeatLabel(int times) {
  if (times == 0) return '';
  if (times < 0) return '∞';
  const digits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$times'.split('').map((d) => digits[int.parse(d)]).join();
}

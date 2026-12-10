// اختبارات شاشة الختمة: اختيار الوحدة، بدء الخطة، وتسجيل وحدة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/services/khatma_plan.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KhatmaDivisions divisions;

  setUpAll(() async {
    divisions = await KhatmaDivisions.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget host(Widget child) => MaterialApp(
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: child,
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('الختمة').evaluate().isNotEmpty &&
          find.text('اختر وحدة الهدف').evaluate().isNotEmpty) {
        return;
      }
    }
  }

  testWidgets('الشاشة تعرض الوحدات الثلاث وأهدافها بأرقام هندية',
      (tester) async {
    final store = KhatmaPlanStore();
    await tester.pumpWidget(host(KhatmaPage(store: store, divisions: divisions)));
    await settle(tester);

    expect(find.text('جزء'), findsWidgets);
    expect(find.text('صفحة'), findsOneWidget);
    expect(find.text('آية'), findsOneWidget);
    expect(find.text('ختمة كاملة = ٣٠ جزءًا'), findsOneWidget);
  });

  testWidgets('بدء ختمة وتسجيل وحدة يزيد التقدّم', (tester) async {
    final store = KhatmaPlanStore();
    await tester.pumpWidget(host(KhatmaPage(store: store, divisions: divisions)));
    await settle(tester);

    await tester.tap(find.text('إنشاء ختمة'));
    await tester.pump();
    await tester.pump();

    expect(store.plan, isNotNull);
    expect(store.plan!.unit, KhatmaUnit.juz);
    expect(store.plan!.completedUnits, 0);

    await tester.tap(find.text('أتممت جزء'));
    await tester.pump();
    await tester.pump();

    expect(store.plan!.completedUnits, 1);
    expect(find.textContaining('أتممت ١ جزء'), findsOneWidget);
  });

  testWidgets('بعد بدء الخطة تختفي أقراص الوحدة و«ابدأ من جديد» يرجّعها',
      (tester) async {
    final store = KhatmaPlanStore();
    await tester.pumpWidget(host(KhatmaPage(store: store, divisions: divisions)));
    await settle(tester);

    await tester.tap(find.text('إنشاء ختمة'));
    await tester.pump();
    await tester.pump();

    expect(find.text('اختر وحدة الهدف'), findsNothing);
    expect(find.textContaining('الختمة الحالية بوحدة'), findsOneWidget);

    await tester.tap(find.text('ابدأ من جديد'));
    await tester.pump();
    await tester.pump();

    expect(store.plan, isNull);
    expect(find.text('اختر وحدة الهدف'), findsOneWidget);
    expect(find.text('إنشاء ختمة'), findsOneWidget);
  });

  testWidgets('تغيير الوحدة إلى صفحة يغيّر الهدف إلى ٦٠٤', (tester) async {
    final store = KhatmaPlanStore();
    await tester.pumpWidget(host(KhatmaPage(store: store, divisions: divisions)));
    await settle(tester);

    await tester.tap(find.text('صفحة'));
    await tester.pump();
    expect(find.text('ختمة كاملة = ٦٠٤ صفحة'), findsOneWidget);

    await tester.tap(find.text('آية'));
    await tester.pump();
    expect(find.text('ختمة كاملة = ٦٢٣٦ آية'), findsOneWidget);
  });
}

// اختبارات شاشة الختمة بإعادة التصميم: المدة، ورد اليوم، التقدم، السجل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final start = DateTime(2026, 12, 10, 9);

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
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('مدة الختمة').evaluate().isNotEmpty ||
          find.textContaining('ورد النهاردة').evaluate().isNotEmpty) {
        return;
      }
    }
  }

  testWidgets('شاشة الإنشاء بتعرض المدد وورد اليوم', (tester) async {
    final store = KhatmaRunsStore();
    await tester.pumpWidget(host(KhatmaPage(store: store, now: start)));
    await settle(tester);

    expect(find.text('مدة الختمة'), findsOneWidget);
    expect(find.text('٣٠ يومًا'), findsOneWidget);
    expect(find.text('١٤ يومًا'), findsOneWidget);
    expect(find.text('وردك: ٢١ صفحة في اليوم'), findsOneWidget);
  });

  testWidgets('بدء ختمة ١٤ يومًا بيحسب الورد ويعرض التقدم', (tester) async {
    final store = KhatmaRunsStore();
    await tester.pumpWidget(host(KhatmaPage(store: store, now: start)));
    await settle(tester);

    await tester.tap(find.text('١٤ يومًا'));
    await tester.pump();
    expect(find.text('وردك: ٤٤ صفحة في اليوم'), findsOneWidget);

    await tester.tap(find.text('ابدأ الختمة'));
    await settle(tester);
    expect(find.textContaining('ورد النهاردة: ٤٤ صفحة'), findsOneWidget);
    expect(find.text('٠٪'), findsOneWidget);
    expect(store.active, isNotNull);
  });

  testWidgets('زر + صفحة بيزوّد التقدم و− بيرجّعه', (tester) async {
    final store = KhatmaRunsStore();
    await store.load();
    await store.start(totalDays: 30, now: start);
    await tester.pumpWidget(host(KhatmaPage(store: store, now: start)));
    await settle(tester);

    await tester.tap(find.text('+ صفحة'));
    await tester.pump();
    expect(find.text('١ من ٦٠٤'), findsOneWidget);

    await tester.tap(find.text('− صفحة'));
    await tester.pump();
    expect(find.text('٠ من ٦٠٤'), findsOneWidget);
  });

  testWidgets('إنهاء الختمة بينقلها للسجل', (tester) async {
    final store = KhatmaRunsStore();
    await store.load();
    await store.start(totalDays: 30, now: start);
    await tester.pumpWidget(host(KhatmaPage(store: store, now: start)));
    await settle(tester);

    await tester.tap(find.text('أنهيت الختمة'));
    await settle(tester);
    expect(find.text('ختمات منتهية'), findsOneWidget);
    expect(store.active, isNull);
  });
}

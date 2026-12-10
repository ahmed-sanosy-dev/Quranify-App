// اختبارات شاشتي المصحف: الفهرس والقارئ.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// انتظار تحميل الأصول: المؤشر الدوّار لا يستقر أبدًا، فلا يصلح pumpAndSettle.
Future<void> settleLoad(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 25),
        ));
    await tester.pump();
    if (find.text('الفاتحة').evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
  });

  Widget host(Widget child) => MaterialApp(
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: child,
      );

  testWidgets('فهرس المصحف يعرض ١١٤ سورة', (tester) async {
    await tester.pumpWidget(host(const MushafPage()));
    await settleLoad(tester);
    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('7 آية'), findsOneWidget);
  });

  testWidgets('القارئ يعرض بسملة السورة قبل أول آية', (tester) async {
    final baqara = mushaf.surah(2)!;
    await tester.pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: baqara)));
    await tester.pump();

    expect(find.text(baqara.basmala!), findsOneWidget);
    expect(find.text('الٓمٓ'), findsOneWidget);
    expect(find.text('286 آية'), findsOneWidget);
  });

  testWidgets('الفاتحة بلا سطر بسملة منفصل لأن بسملتها آيتها الأولى',
      (tester) async {
    final fatiha = mushaf.surah(1)!;
    await tester.pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: fatiha)));
    await tester.pump();

    expect(fatiha.basmala, isNull);
    expect(find.text(mushaf.verse(1, 1)!.uthmani), findsOneWidget);
    expect(find.text('7 آية'), findsOneWidget);
  });
}

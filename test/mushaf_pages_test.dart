// اختبارات شاشتي المصحف: الفهرس والقارئ.
import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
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

  // ١٦ ديسمبر ٢٠٢٦: المندوبين مضافين — حالة تحميل المصحف بقت من لغة
  // الأسطح وبتحتاج تعريب. التطبيق دايمًا عنده، الهارنس هو اللي كان ناقصه.
  Widget host(Widget child) => MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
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
    expect(find.text('٧ آيات'), findsOneWidget);
    _expectNoLatinDigits(tester);
  });

  testWidgets('بحث الآيات يعرض النتيجة برقم عربي هندي', (tester) async {
    await tester.pumpWidget(host(const MushafPage()));
    await settleLoad(tester);
    await tester.tap(find.text('الآيات'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'الحي القيوم');
    await tester.pump();
    expect(find.text('آية ٢٥٥'), findsOneWidget);
    expect(find.text('البقرة'), findsOneWidget);
    _expectNoLatinDigits(tester);
  });

  testWidgets('القارئ يعرض بسملة السورة قبل أول آية', (tester) async {
    final baqara = mushaf.surah(2)!;
    await tester
        .pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: baqara)));
    await tester.pump();

    expect(find.text(baqara.basmala!), findsOneWidget);
    expect(find.text('الٓمٓ'), findsOneWidget);
    expect(find.text('٢٨٦ آية'), findsOneWidget);
    _expectNoLatinDigits(tester);
  });

  testWidgets('الفاتحة بلا سطر بسملة منفصل لأن بسملتها آيتها الأولى',
      (tester) async {
    final fatiha = mushaf.surah(1)!;
    await tester
        .pumpWidget(host(MushafSurahPage(mushaf: mushaf, surah: fatiha)));
    await tester.pump();

    expect(fatiha.basmala, isNull);
    expect(find.text(mushaf.verse(1, 1)!.uthmani), findsOneWidget);
    expect(find.text('٧ آيات'), findsOneWidget);
    _expectNoLatinDigits(tester);
  });
}

/// فحص أن كل نص ظاهر على الشاشتين بأرقام عربية هندية.
void _expectNoLatinDigits(WidgetTester tester) {
  final texts = tester.widgetList<Text>(find.byType(Text));
  for (final text in texts) {
    final data = text.data;
    if (data == null) continue;
    expect(RegExp(r'[0-9]').hasMatch(data), isFalse,
        reason: 'نص بأرقام لاتينية: $data');
  }
}

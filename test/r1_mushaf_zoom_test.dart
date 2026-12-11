// R1-١ (١١ ديسمبر ٢٠٢٦): تكبير الخط في «صفحات» ما كانش بيعمل أي حاجة على
// الصفحة الكاملة. صفحة ٥٥٢ كانت بتترسم بايت ببايت زي ما هي قبل وبعد خطوتين
// تكبير (md5 0efe75344fc3ce6afe0d821b077ec0cd في الحالتين)، لأن التكبير كان
// بيوسّع حدود البحث عن أكبر حجم يدخل الارتفاع، والبحث بيرجع لنفس الحجم.
//
// الاختبار ده بيقيس تلات حاجات على صفحة ٥٥٢ نفسها:
//   ١) حجم الخط الفعلي للنص القرآني بيكبر مع التكبير.
//   ٢) رسم الصفحة (PNG) بيختلف — مش نفس البايتات.
//   ٣) الصفحة المكبّرة بتمرّر رأسيًا بدل ما النص يتقص.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const Size kLogical = Size(390, 844);

Widget host(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

/// حجم الخط الفعلي على أول مقطع نص في الصفحة.
double verseFontSize(WidgetTester tester) {
  final text = tester.widget<Text>(find
      .byWidgetPredicate((widget) =>
          widget is Text &&
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>)
              .value
              .startsWith(mushafVerseTextKeyPrefix))
      .first);
  return text.textSpan!.style!.fontSize!;
}

/// رسم الصفحة كامل (بكسل حقيقي) كبايتات PNG.
Future<Uint8List> capturePng(WidgetTester tester, GlobalKey boundaryKey) async {
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MushafPages pages;
  late QuranMushaf mushaf;

  setUpAll(() async {
    // خطوط التطبيق: بدونها الرسم بيطلع مربعات، والصور دليل لازم يتقرأ.
    for (final entry in <String, List<String>>{
      'IBMPlexSansArabic': [
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      ],
      'ReemKufi': [
        'assets/fonts/ReemKufi-Regular.ttf',
        'assets/fonts/ReemKufi-Medium.ttf',
        'assets/fonts/ReemKufi-Bold.ttf',
      ],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final path in entry.value) {
        loader.addFont(rootBundle.load(path));
      }
      await loader.load();
    }
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('صفحة ٥٥٢ بتتغيّر فعلًا لما الخط يتكبّر مرتين', (tester) async {
    tester.view.physicalSize = kLogical;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final boundaryKey = GlobalKey();

    Future<void> openPage() async {
      await tester.pumpWidget(RepaintBoundary(
        key: boundaryKey,
        child: host(MushafPagesPage(mushaf: mushaf, pages: pages, initialPage: 552)),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await openPage();
    final baseFont = verseFontSize(tester);
    final basePng = await tester.runAsync(() => capturePng(tester, boundaryKey));
    await tester.runAsync(() async {
      await File('/tmp/r1_zoom_before.png').writeAsBytes(basePng!);
    });

    // خطوتان تكبير زي ما المستخدم بيعمل من قائمة الصفحة.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('خيارات الصفحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تكبير الخط').last);
      await tester.pumpAndSettle();
    }

    final zoomedFont = verseFontSize(tester);
    final zoomedPng = await tester.runAsync(() => capturePng(tester, boundaryKey));
    await tester.runAsync(() async {
      await File('/tmp/r1_zoom_after.png').writeAsBytes(zoomedPng!);
    });

    // ١) الخط كبر فعلًا (خطوتان × ٠٫١ = ١٫٢).
    expect(zoomedFont, greaterThan(baseFont * 1.15));
    expect(zoomedFont, closeTo(baseFont * 1.2, 0.6));

    // ٢) الرسم مختلف: الصفحة مش متطابقة بايت ببايت.
    expect(zoomedPng, isNot(equals(basePng)));

    // ٣) الصفحة المكبّرة بتمرّر رأسيًا بدل ما النص يتقص.
    expect(find.byType(SingleChildScrollView), findsWidgets);

    // ٤) الحجم المحفوظ بيتقرأ تاني لما الصفحة تتفتح من جديد.
    await openPage();
    expect(verseFontSize(tester), closeTo(zoomedFont, 0.6));
  });

  testWidgets('التصغير بيرجّع الخط أصغر من الأصلي', (tester) async {
    tester.view.physicalSize = kLogical;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
        host(MushafPagesPage(mushaf: mushaf, pages: pages, initialPage: 552)));
    await tester.pump();
    final baseFont = verseFontSize(tester);

    await tester.tap(find.byTooltip('خيارات الصفحة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تصغير الخط').last);
    await tester.pumpAndSettle();

    expect(verseFontSize(tester), lessThan(baseFont));
  });
}

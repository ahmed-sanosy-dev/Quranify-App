import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/ink_centered_text.dart';
import 'package:quran_fi/components/surah_shapes.dart';
import 'package:quran_fi/components/verse_cell.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/app_themes.dart';

/// رقم السورة جوه الدايرة لازم يتوسّط **بحبره** مش بصندوق النص.
///
/// عيب مقيس ٢٤ ديسمبر ٢٠٢٦ (مراجعة ٣٩٠×٨٤٤): الأرقام كانت مايلة لتحت جوه
/// الدواير، لأن صندوق النص فيه صعود ونزول. القياس هنا من مواضع الحبر على
/// الشاشة (`getBoxesForSelection`) مش من النص المنطقي.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final family in <String, List<String>>{
      'IBMPlexSansArabic': <String>[
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      ],
      'ReemKufi': <String>[
        'assets/fonts/ReemKufi-Regular.ttf',
        'assets/fonts/ReemKufi-Medium.ttf',
      ],
    }.entries) {
      final loader = FontLoader(family.key);
      for (final path in family.value) {
        if (!File(path).existsSync()) continue;
        loader.addFont(Future<ByteData>.value(
          ByteData.view(File(path).readAsBytesSync().buffer),
        ));
      }
      await loader.load();
    }
  });

  // أرقام الآيات جوه دوايرها في سطح القراءة: نفس العيب ونفس المقياس.
  for (final ayah in <int>[1, 7, 25, 255]) {
    testWidgets('رقم الآية $ayah في نص قرصه', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final verse = QuranVerse(
        surah: 1,
        ayah: ayah,
        uthmani: 'بِسْمِ ٱللَّهِ',
        simple: 'بسم الله',
      );
      await tester.pumpWidget(MaterialApp(
        theme: kMihrabTheme.themeData,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: VerseCell(verse: verse),
            ),
          ),
        ),
      ));
      await tester.pump();

      // القرص هو الـContainer اللي جواه النص. لازم نقيس على حدوده الحقيقية
      // المرسومة، مش على InkCenteredText نفسه: جذره Transform، والـTransform
      // بيزحزح الصندوق مع الحبر فالمقارنة تبقى دايرة في نفسها.
      final disc = tester.getRect(find
          .ancestor(
            of: find.byType(InkCenteredText),
            matching: find.byType(Container),
          )
          .first);
      // RenderParagraph جوه الـTransform (مش جذره).
      final paragraph = tester.renderObject<RenderParagraph>(find.descendant(
        of: find.byType(InkCenteredText),
        matching: find.byType(Text),
      ));
      final label = paragraph.text.toPlainText();
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: label.length),
      );
      expect(boxes, isNotEmpty);
      final ink = boxes
          .map((box) => box.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      final inkCenter =
          paragraph.localToGlobal(ink.topLeft) + Offset(ink.width / 2, ink.height / 2);
      expect((inkCenter.dy - disc.center.dy).abs(), lessThanOrEqualTo(1.0),
          reason: 'رقم الآية $ayah مش في نص القرص رأسيًا: '
              'حبر=$inkCenter مركز=${disc.center}');
    });
  }

  for (final number in <String>['١', '٢', '٧', '٥٨']) {
    testWidgets('الرقم $number في نص الدايرة', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(
        theme: kMihrabTheme.themeData,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: SurahNumberBadge(number: number, size: 38),
            ),
          ),
        ),
      ));
      await tester.pump();

      final badge = tester.getRect(find.byType(SurahNumberBadge));
      final paragraph = tester.renderObject<RenderParagraph>(find.text(number));
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: number.length),
      );
      expect(boxes, isNotEmpty, reason: 'مفيش حبر للرقم $number');
      final ink = boxes
          .map((box) => box.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      final topLeft = paragraph.localToGlobal(ink.topLeft);
      final inkCenter = topLeft + Offset(ink.width / 2, ink.height / 2);

      expect((inkCenter.dy - badge.center.dy).abs(), lessThanOrEqualTo(1.0),
          reason: 'الرقم $number مش في نص الدايرة رأسيًا: '
              'حبر=$inkCenter مركز=${badge.center}');
      expect((inkCenter.dx - badge.center.dx).abs(), lessThanOrEqualTo(1.0),
          reason: 'الرقم $number مش في نص الدايرة أفقيًا: '
              'حبر=$inkCenter مركز=${badge.center}');
    });
  }
}

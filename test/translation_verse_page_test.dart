// سطح ترجمة الآية (البند ج): عربي فوق، ترجمة، حواشي، إسناد — في سطح واحد
// بيتسحب بطوله. الاختبار بيبني على أسوأ حالة حقيقية من الحزمة (٥٩:٢٣: ٨
// حواشي و٧٧٧ حرف) وعلى آية من غير حواشي (٤٦٢٣ آية كده).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/translation_text.dart';
import 'package:quran_fi/pages/translation_verse_page.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  final bundle = jsonDecode(
    File('assets/translations/english_saheeh/text.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final metaJson = jsonDecode(
    File('assets/translations/english_saheeh/meta.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final meta = TranslationMeta.fromJson(metaJson);

  Map<String, dynamic> ayahOf(int surah, int ayah) {
    final s = (bundle['surahs'] as List)
            .firstWhere((item) => (item as Map<String, dynamic>)['s'] == surah)
        as Map<String, dynamic>;
    return (s['ayat'] as List)
            .firstWhere((item) => (item as Map<String, dynamic>)['a'] == ayah)
        as Map<String, dynamic>;
  }

  String uthmaniOf(int surah, int ayah) {
    for (final line
        in File('assets/quran/quran-uthmani.txt').readAsLinesSync()) {
      final parts = line.split('|');
      if (parts.length >= 3 &&
          int.tryParse(parts[0]) == surah &&
          int.tryParse(parts[1]) == ayah) {
        return parts[2];
      }
    }
    throw StateError('آية مش موجودة: $surah:$ayah');
  }

  Widget wrap(Widget child) => MaterialApp(
        home: Directionality(textDirection: TextDirection.rtl, child: child),
      );

  testWidgets('٥٩:٢٣ — ٨ حواشي ظاهرة كاملة، والإسناد في الآخر', (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final raw = ayahOf(59, 23);
    await tester.pumpWidget(wrap(TranslationVersePage(
      verse: QuranVerse(
        surah: 59,
        ayah: 23,
        uthmani: uthmaniOf(59, 23),
        simple: 'هو الله الذي لا اله الا هو',
      ),
      translated: TranslatedVerse(
        text: raw['t'] as String,
        footnotes: raw['f'] as String?,
      ),
      meta: meta,
      surahName: 'الحشر',
    )));
    await tester.pumpAndSettle();

    // الآية كاملة: النص العثماني كله موجود في الشجرة، مش مقطوع.
    final full = uthmaniOf(59, 23);
    final arabic = find.byWidgetPredicate((widget) =>
        widget is Text &&
        widget.textSpan != null &&
        widget.textSpan!.toPlainText().contains(full));
    expect(arabic, findsOneWidget,
        reason: 'الآية تتعرض كاملة — نص ناقص في المصحف أسوأ عطل ممكن');
    // وبتاخد أكتر من سطرين: ١٧٩ حرف في ٢٤sp مش هتخلص في سطرين.
    expect(tester.getSize(arabic).height, greaterThan(3 * 24 * 1.95),
        reason: 'الارتفاع يكفي الآية كلها، مش سطرين مقطوعين');
    // رقم الآية في قرص بإطار في آخر النص.
    expect(find.text('٢٣'), findsOneWidget);
    // ٨ حواشي: ٨ أقراص في البلوك + ٨ أقراص جوه النص نفسه.
    expect(find.byType(TranslationMarker), findsNWidgets(16));
    expect(find.textContaining('Refer to footnote in 2:129.'), findsOneWidget);
    expect(find.textContaining('الحواشي'), findsOneWidget);
    // الإسناد بالعنوان والنسخة من meta.json، والنسخة عربية-هندية.
    expect(find.textContaining(meta.title), findsOneWidget);
    expect(find.textContaining(meta.version), findsOneWidget);
    expect(find.textContaining('١.١.٢'), findsNothing,
        reason: 'رقم النسخة لاتيني على كل سطح');
    // العنوان ما بيكررش اسم الناشر مرتين (title فيه الناشر جواه).
    final attribution = tester.widget<Text>(find.textContaining(meta.title));
    expect(meta.title.split(meta.publisher).length - 1, 1,
        reason: 'الناشر جوه العنوان مرة واحدة');
    expect(attribution.data!.split(meta.publisher).length - 1, 1);
  });

  testWidgets('آية من غير حواشي: البلوك بيتطوى تمامًا', (tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // أول آية في الحزمة من غير حواشي (٤٦٢٣ آية كده).
    late int s0, a0;
    outer:
    for (final surah in bundle['surahs'] as List) {
      final map = surah as Map<String, dynamic>;
      for (final ayah in map['ayat'] as List) {
        final item = ayah as Map<String, dynamic>;
        final f = item['f'] as String?;
        if (f == null || f.isEmpty) {
          s0 = map['s'] as int;
          a0 = item['a'] as int;
          break outer;
        }
      }
    }
    final raw = ayahOf(s0, a0);
    await tester.pumpWidget(wrap(TranslationVersePage(
      verse: QuranVerse(
        surah: s0,
        ayah: a0,
        uthmani: 'قُلْ هُوَ اللَّهُ أَحَدٌ',
        simple: 'قل هو الله احد',
      ),
      translated: TranslatedVerse(
        text: raw['t'] as String,
        footnotes: raw['f'] as String?,
      ),
      meta: meta,
      surahName: 'الإخلاص',
    )));
    await tester.pumpAndSettle();

    expect(find.textContaining('الحواشي'), findsNothing,
        reason: '٤٦٢٣ آية من غير حواشي: مفيش عنوان ولا مساحة محجوزة');
    // مفيش أقراص خالص: لا في النص ولا في البلوك.
    expect(find.byType(TranslationMarker), findsNothing);
  });

  testWidgets('في قائمة الحواشي: فراغ حقيقي بين القرص وأول كلمة',
      (tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final raw = ayahOf(59, 23);
    await tester.pumpWidget(wrap(TranslationVersePage(
      verse: QuranVerse(
        surah: 59,
        ayah: 23,
        uthmani: uthmaniOf(59, 23),
        simple: 'هو الله الذي لا اله الا هو',
      ),
      translated: TranslatedVerse(
        text: raw['t'] as String,
        footnotes: raw['f'] as String?,
      ),
      meta: meta,
      surahName: 'الحشر',
    )));
    await tester.pumpAndSettle();

    // أول حاشية: القرص اللي جنبها والفراغ بينه وبين النص.
    final firstNote = find.textContaining('And owner of everything');
    final noteRect = tester.getRect(firstNote);
    final discs = find.byType(TranslationMarker);
    // ٨ أقراص في النص + ٨ في البلوك؛ اللي جنب أول حاشية هو التاسع.
    final discRect = tester.getRect(discs.at(8));

    // المسافة بين حد القرص الأقرب للنص وبداية النص.
    final gap = noteRect.left > discRect.right
        ? noteRect.left - discRect.right
        : discRect.left - noteRect.right;
    expect(gap, greaterThanOrEqualTo(4),
        reason: 'الفراغ بين القرص وأول كلمة لازم يبان (كان صفر)');
    expect(TranslationMarker.gap, 6);
  });
}

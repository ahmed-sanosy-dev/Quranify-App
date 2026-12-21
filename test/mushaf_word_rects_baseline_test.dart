// ١٧ ديسمبر ٢٠٢٦ — مرجع رقمي لمكان الهايلايت في صفحة المصحف.
//
// الغرض: قبل أي إعادة توصيل لـ`_playingWord` (تحويل الـ`setState` على مستوى
// الصفحة لـ`ValueNotifier` + `ValueListenableBuilder`)، لازم يبقى فيه رقم
// محفوظ لمستطيلات الكلمات. من غيره، مفيش طريقة نعرف إن الحروف ما اتحركتش —
// الصورة بتقول «شكلها زي ما هي»، الرقم بيقول «متحركتش ولو ٠٫٥ بكسل».
//
// المستطيلات دي هي نفس اللي `_MarksPainter` بيرسمها، مأخوذة من نفس الـ
// `TextPainter.layout` — مش حساب تاني بالتوازي.
//
// التشغيل: لو الملف مش موجود بيتكتب ويعدّي (أول مرة). بعد كده المقارنة
// بالمسامحة ٠٫٥px، وأي فرق أكبر = فشل.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_page_text.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';

const String _baselinePath = 'test/goldens/word_rects_baseline.json';

/// مسامحة ٠٫٥px: أقل من كده تقريب فاصلة عايم، وأكتر منه حركة حقيقية.
const double _tolerance = 0.5;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const colors = ColorScheme.light(primary: Color(0xFF1E443B));
  const double width = 360;
  const double fontSize = 20;

  late List<QuranVerse> verses;

  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    // أول ٥ آيات من البقرة: كفاية إن الكلام يلف على أكتر من سطر.
    verses = mushaf.versesOf(2).take(5).toList();
  });

  testWidgets('مستطيلات الكلمات مطابقة للمرجع المحفوظ', (tester) async {
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: fontSize,
      // الآية ١ في البقرة كلمة واحدة («الم»)، فالتمييز على الآية ٣ عشان
      // يبقى فيه كلمات تكفي إن الكلام يلف على أكتر من سطر.
      highlighted: (surah: verses[2].surah, ayah: verses[2].ayah),
      highlightedWord: 3,
      style: VerseHighlightStyle.color,
      wordWashAlpha: 0.15,
    );

    MushafPageText.debugLastWordRects = null;
    MushafPageText.debugLastVerseRects = null;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: MushafPageText(
                spans: built.spans,
                marks: built.marks,
                style: const TextStyle(fontSize: fontSize, height: 1.6),
                textAlign: TextAlign.center,
                accent: colors.primary,
                highlightStyle: VerseHighlightStyle.color,
                washAlpha: 0.15,
              ),
            ),
          ),
        ),
      ),
    );

    final rects = MushafPageText.debugLastWordRects;
    expect(rects, isNotNull,
        reason: 'الرسّام ما حسبش مستطيلات — الهايلايت نفسه مش شغال');
    expect(rects!, isNotEmpty);

    List<List<double>> flatten(List<Rect> rs) => <List<double>>[
          for (final r in rs) <double>[r.left, r.top, r.width, r.height],
        ];
    final current = flatten(rects);
    final currentVerse = flatten(MushafPageText.debugLastVerseRects!);

    final file = File(_baselinePath);
    if (!file.existsSync()) {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(
        const JsonEncoder.withIndent('  ').convert(<String, Object>{
          'note': 'مرجع مستطيلات الكلمات في صفحة المصحف — لا يُعدّل يدويًا',
          'width': width,
          'fontSize': fontSize,
          'verses': verses.length,
          'highlightedWord': 3,
          'count': current.length,
          'rects': current,
          'verseCount': currentVerse.length,
          'verseRects': currentVerse,
        }),
      );
      fail('مفيش مرجع محفوظ — اتكتب الجديد في $_baselinePath. '
          'راجعه واعمله كوميت، وبعدها التشغيل الجاي هيقارن بيه.');
    }

    final saved = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;

    void compare(String key, List<List<double>> actual, String label) {
      final expected = ((saved[key] as List<Object?>?) ?? const <Object?>[])
          .map((row) =>
              (row as List<Object?>).cast<num>().map((n) => n.toDouble()).toList())
          .toList();
      expect(actual, hasLength(expected.length),
          reason: '$label: العدد اتغيّر — ده تغيير في تقسيم النص نفسه');
      for (var i = 0; i < expected.length; i++) {
        for (var j = 0; j < 4; j++) {
          final diff = (actual[i][j] - expected[i][j]).abs();
          expect(diff, lessThanOrEqualTo(_tolerance),
              reason: '$label $i تغيّر مستطيله في المحور $j '
                  'بمقدار ${diff.toStringAsFixed(3)}px — الحروف اتحركت');
        }
      }
    }

    compare('rects', current, 'الكلمة المعلَّمة');
    compare('verseRects', currentVerse, 'الآية');
  });
}

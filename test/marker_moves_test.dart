// حركة علامة المتابعة: من آية لآية، في الأربعة ثيمات — بلا صوت حقيقي.
//
// ليه الاختبار ده: على الإيميوليتور الصوت مابقاش بيتقدّم، فالحركة **ماتقاستش
// على جهاز**. اللي بيتقاس هنا هو الرسم نفسه: `MushafPageText` بياخد
// `highlighted` (اللي جاي من `_playingVerse` ← `player.currentAyah`) وبيرسم
// عليه، فالاختبار بيحرّكه ١ → ٤ ويقيس إن اللون والمكان اتحركوا واللي قبله رجع.
//
// `test/verse_player_test.dart` بيثبت النص التاني من السلسلة: إن
// `currentAyah` نفسه بيتقدّم لما الملف يخلص (٢→٣→٤، والوقفة عند آخر النطاق).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/themes/app_themes.dart';

/// لون السبن اللي بيغطي الموضع [index] في النص المتصل.
Color? _colorAt(List<InlineSpan> spans, int index) {
  var offset = 0;
  for (final span in spans) {
    final text = span is TextSpan ? (span.text ?? '') : '';
    final length = text.length;
    if (index >= offset && index < offset + length) {
      return (span as TextSpan).style?.color;
    }
    offset += length;
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<QuranVerse> verses;

  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    // أول ٥ آيات من البقرة: الآية ١ «الم» قصيرة، فالنطاق بيتحرك بوضوح.
    verses = mushaf.versesOf(2).take(5).toList();
  });

  for (final spec in kTarteelThemes) {
    test('العلامة بتتنقل من آية ١ لآية ٤ — ${spec.nameAr}', () {
      final colors = spec.themeData.colorScheme;

      MushafVerseMarks build(int ayah) => buildMushafVerseText(
            verses: verses,
            colors: colors,
            fontSize: 20,
            highlighted: (surah: 2, ayah: ayah),
            style: VerseHighlightStyle.color,
            wordWashAlpha: 0.20,
          ).marks;

      final built1 = buildMushafVerseText(
        verses: verses,
        colors: colors,
        fontSize: 20,
        highlighted: (surah: 2, ayah: 1),
        style: VerseHighlightStyle.color,
        wordWashAlpha: 0.20,
      );
      final at1 = built1.marks.verse!;
      expect(
        _colorAt(built1.spans, at1.start),
        colors.primary,
        reason: 'الآية ١ لازم تكون بلون التمييز — ${spec.nameAr}',
      );
      final ayah4Range = built1.marks.rangeOf(2, 4)!;
      expect(
        _colorAt(built1.spans, ayah4Range.start),
        isNot(colors.primary),
        reason: 'الآية ٤ مش معلَّمة في الحالة دي — ${spec.nameAr}',
      );

      final built4 = buildMushafVerseText(
        verses: verses,
        colors: colors,
        fontSize: 20,
        highlighted: (surah: 2, ayah: 4),
        style: VerseHighlightStyle.color,
        wordWashAlpha: 0.20,
      );
      final at4 = built4.marks.verse!;

      // ١) المكان اتحرك.
      expect(at4.start, isNot(at1.start),
          reason: 'نطاق العلامة لازم يتغيّر — ${spec.nameAr}');
      // ٢) الآية ٤ بقت معلَّمة.
      expect(_colorAt(built4.spans, at4.start), colors.primary,
          reason: 'الآية ٤ لازم تبقى بلون التمييز — ${spec.nameAr}');
      // ٣) الآية ١ رجعت عادي (مش لسه معلَّمة).
      expect(_colorAt(built4.spans, at1.start), isNot(colors.primary),
          reason: 'الآية ١ لازم ترجع طبيعي — ${spec.nameAr}');
      // ٤) مارك واحد بس في النص: مفيش آيتين معلَّمتين في نفس اللحظة.
      final primaryStarts = <int>[];
      for (final verse in verses) {
        final range = built4.marks.rangeOf(verse.surah, verse.ayah)!;
        if (_colorAt(built4.spans, range.start) == colors.primary) {
          primaryStarts.add(verse.ayah);
        }
      }
      expect(primaryStarts, <int>[4],
          reason: 'علامة واحدة بس — ${spec.nameAr}');
      expect(build(1).verse!.start, at1.start);
    });
  }
}

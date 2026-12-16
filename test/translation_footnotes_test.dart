// الحواشي: الفصل بالعلامة مش بالسطر، وكل علامة في النص لها حاشية واحدة،
// و٤٦٢٣ آية من غير حواشي خالص فالبلوك بيتطوى تمامًا.
//
// الأرقام دي مقيسة من الحزمة نفسها (`assets/translations/english_saheeh`)،
// والاختبار بيعيد القياس كل مرة — لو الحزمة اتغيّرت الأرقام هتتغير معاها
// والاختبار هو اللي هيقول.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/bundled_translation.dart';

void main() {
  final bundle = jsonDecode(
    File('assets/translations/english_saheeh/text.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  Iterable<Map<String, dynamic>> allAyat() sync* {
    for (final surah in bundle['surahs'] as List) {
      for (final ayah in (surah as Map<String, dynamic>)['ayat'] as List) {
        yield ayah as Map<String, dynamic>;
      }
    }
  }

  test('كل الـ١٩٠٤ حاشية بتتفصل، وكل علامة في النص لها حاشية واحدة', () {
    var notes = 0;
    var ayatWithNotes = 0;
    for (final ayah in allAyat()) {
      final verse = TranslatedVerse(
        text: ayah['t'] as String,
        footnotes: ayah['f'] as String?,
      );
      final parsed = verse.notes;
      if (parsed.isNotEmpty) ayatWithNotes++;
      notes += parsed.length;
      expect(parsed.keys.toSet(), verse.markerNumbers.toSet(),
          reason: 'علامة في ${ayah['a']} من غير حاشية أو العكس');
    }
    expect(notes, 1904);
    expect(ayatWithNotes, 1613);
  });

  test('الفصل بالعلامة: حاشية فيها سطر جديد بتفضل حاشية واحدة', () {
    final notes = parseFootnotes(
      '[7] أول سطر\nوباقي الحاشية في سطر تاني\n[8] حاشية تانية',
    );
    expect(notes.keys, [7, 8]);
    expect(notes[7], 'أول سطر\nوباقي الحاشية في سطر تاني');
    expect(notes[8], 'حاشية تانية');
  });

  test('٤٦٢٣ آية من غير حواشي: الخريطة فاضية (البلوك بيتطوى)', () {
    var empty = 0;
    for (final ayah in allAyat()) {
      final notes = parseFootnotes(ayah['f'] as String?);
      if (notes.isEmpty) empty++;
      expect(parseFootnotes(null), isEmpty);
    }
    expect(empty, 4623);
  });

  test('أسوأ حالة: ٥٩:٢٣ ب٨ حواشي و٧٧٧ حرف', () {
    final ayah = allAyat().firstWhere((a) =>
        (bundle['surahs'] as List)
            .any((s) => (s as Map<String, dynamic>)['s'] == 59) &&
        a['a'] == 23 &&
        true);
    // نقيّد البحث على سورة ٥٩ نفسها.
    final s59 = (bundle['surahs'] as List)
            .firstWhere((s) => (s as Map<String, dynamic>)['s'] == 59)
        as Map<String, dynamic>;
    final a23 = (s59['ayat'] as List)
            .firstWhere((a) => (a as Map<String, dynamic>)['a'] == 23)
        as Map<String, dynamic>;
    expect(ayah['a'], 23);
    final notes = parseFootnotes(a23['f'] as String);
    expect(notes, hasLength(8));
    expect(notes.keys, [1658, 1659, 1660, 1661, 1662, 1663, 1664, 1665]);
    expect((a23['f'] as String).length, 777);
    expect((a23['t'] as String).length, 283);
    expect(notes[1663], 'Refer to footnote in 2:129.');
  });

  test('أقصى عدد حواشي في آية واحدة ٨، والتوزيع زي المقيس', () {
    final counts = <int, int>{};
    var max = 0;
    for (final ayah in allAyat()) {
      final n = parseFootnotes(ayah['f'] as String?).length;
      counts[n] = (counts[n] ?? 0) + 1;
      if (n > max) max = n;
    }
    expect(max, 8);
    expect(counts[0], 4623);
    expect(counts[1], 1388);
    expect(counts[2], 181);
    expect(counts[8], 1);
  });
}

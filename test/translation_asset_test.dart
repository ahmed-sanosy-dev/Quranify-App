// أصل الترجمة: لازم يكون كامل، وميتاه يقول مين الناشر وأي نسخة وأي اتجاه،
// والنص مايكونش اتعدّل (علامات الحواشي لسه مكانها والنص في حقل لوحده).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, dynamic> text;
  late Map<String, dynamic> meta;

  setUpAll(() {
    text = jsonDecode(File('assets/translations/english_saheeh/text.json')
        .readAsStringSync()) as Map<String, dynamic>;
    meta = jsonDecode(File('assets/translations/english_saheeh/meta.json')
        .readAsStringSync()) as Map<String, dynamic>;
  });

  test('الميتا: الناشر نور والمصدر QuranEnc والنسخة مسجّلة', () {
    expect(meta['key'], 'english_saheeh');
    expect(meta['publisher'], 'Noor International Center');
    expect(meta['version'], matches(RegExp(r'^\d+\.\d+\.\d+')));
    expect(meta['direction'], 'ltr');
    expect(meta['surahs'], 114);
    expect(meta['ayat'], 6236);
    expect(meta['source'], contains('quranenc.com'));
  });

  test('١١٤ سورة و٦٢٣٦ آية بترقيم متصل ومفيش آية فاضية', () {
    final surahs = text['surahs'] as List;
    expect(surahs, hasLength(114));
    var total = 0;
    for (final surah in surahs) {
      final ayat = (surah as Map)['ayat'] as List;
      total += ayat.length;
      for (var i = 0; i < ayat.length; i++) {
        final ayah = ayat[i] as Map;
        expect(ayah['a'], i + 1, reason: 'ترقيم سورة ${surah['s']}');
        expect((ayah['t'] as String).trim(), isNotEmpty);
      }
    }
    expect(total, 6236);
  });

  test('النص زي ما الناشر أصدره: علامات الحواشي مكانها والحواشي في حقل لوحده',
      () {
    final first = (text['surahs'] as List).first as Map;
    final ayah = (first['ayat'] as List).first as Map;
    // العلامة [2] جوه نص الآية — التطبيق مابيشيلهاش.
    expect(ayah['t'], contains('[2]'));
    expect(ayah['t'], startsWith('In the name of Allāh'));
    // الحاشي نفسها في حقل مستقل، مش محذوفة ولا مدموجة.
    expect(ayah['f'], contains('[2] Allāh is a proper name'));
  });

  test('آية الكرسي موجودة بنصها', () {
    final surah2 = (text['surahs'] as List)[1] as Map;
    final ayat = surah2['ayat'] as List;
    final kursi = ayat.firstWhere((item) => (item as Map)['a'] == 255) as Map;
    expect(kursi['t'], contains('Allāh - there is no deity except Him'));
  });
}

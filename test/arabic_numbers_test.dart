// قاعدة الأرقام العربية الهندية وجمع «آية».
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';

void main() {
  test('كل رقم لاتيني يصير عربيًا هنديًا', () {
    expect(arabicDigits(0), '٠');
    expect(arabicDigits(7), '٧');
    expect(arabicDigits(286), '٢٨٦');
    expect(arabicDigits('آية 12 من 114'), 'آية ١٢ من ١١٤');
  });

  test('جمع «آية» على ١ و٢ و٣ و٧ و١١ و٢٨٦', () {
    expect(ayahCountLabel(1), '١ آية');
    expect(ayahCountLabel(2), '٢ آيتان');
    expect(ayahCountLabel(3), '٣ آيات');
    expect(ayahCountLabel(7), '٧ آيات');
    expect(ayahCountLabel(11), '١١ آية');
    expect(ayahCountLabel(286), '٢٨٦ آية');
  });

  test('جمع «ذكر» على ١ و٢ و٣ و٧ و١١ و٢٧', () {
    expect(zikrCountLabel(1), '١ ذكر');
    expect(zikrCountLabel(2), '٢ ذكران');
    expect(zikrCountLabel(3), '٣ أذكار');
    expect(zikrCountLabel(7), '٧ أذكار');
    expect(zikrCountLabel(11), '١١ ذكرًا');
    expect(zikrCountLabel(27), '٢٧ ذكرًا');
  });

  test('لا رقم لاتيني يبقى في أي صيغة', () {
    for (final n in [1, 2, 3, 7, 11, 286, 6236]) {
      expect(RegExp(r'[0-9]').hasMatch(ayahCountLabel(n)), isFalse);
    }
  });
}

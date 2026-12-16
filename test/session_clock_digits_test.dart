// موضع الوقوف في كارت «كمّل من حيث وقفت» بأرقام عربية-هندية.
//
// ١٦ ديسمبر ٢٠٢٦: الجولدن كشف `8:32` بأرقام لاتينية في `home-resume.png`.
// المصدر: `_clock()` في `surahs_page.dart` كان بيبني `'$minutes:$seconds'`
// بلا `arabicDigits`. القاعدة: كل رقم المستخدم بيعدّه عربي-هندي.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/surahs_page.dart';

void main() {
  test('موضع الوقوف بيتكتب بأرقام عربية-هندية', () {
    expect(sessionClockLabel(const Duration(minutes: 8, seconds: 32)), '٨:٣٢');
    expect(sessionClockLabel(const Duration(minutes: 0, seconds: 5)), '٠:٠٥');
    expect(sessionClockLabel(const Duration(minutes: 61, seconds: 7)), '٦١:٠٧');
  });

  test('مفيش رقم لاتيني في أي مخرج', () {
    for (final d in <Duration>[
      const Duration(seconds: 0),
      const Duration(minutes: 3, seconds: 9),
      const Duration(minutes: 125, seconds: 59),
    ]) {
      final label = sessionClockLabel(d);
      expect(RegExp(r'[0-9]').hasMatch(label), isFalse,
          reason: 'رقم لاتيني في «$label»');
    }
  });
}

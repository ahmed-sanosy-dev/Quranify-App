// عيوب R5 في الإعدادات: مدخلين لنفس الشاشة، واسم سورة لاتيني جنب رقم عربي.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surah_shapes.dart';
import 'package:quran_fi/models/surah.dart';

void main() {
  test('R5-٢: سطر البطاقة المصغّرة عربي بالكامل', () {
    final caption = surahCardCaption(
      Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'),
    );
    expect(caption, '١ · الفاتحة');
    expect(RegExp(r'[A-Za-z]').hasMatch(caption), isFalse);
  });
}

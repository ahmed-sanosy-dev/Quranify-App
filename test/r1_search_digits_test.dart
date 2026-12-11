// R1 (١٢ ديسمبر ٢٠٢٦): البحث برقم السورة كان بيفشل مع الأرقام العربية
// الهندية (٠-٩) والفارسية (۰-۹). «١٨» ما كانتش بتلاقي الكهف، «18» كانت.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/services/surah_search.dart';

void main() {
  final kahf = Surah(
      id: 18,
      title: 'Al-Kahf',
      arabicTitle: 'الكهف',
      revelationPlace: 'makkah',
      versesCount: 110);

  test('الرقم العربي الهندي يلاقي السورة', () {
    expect(surahMatchesQuery(kahf, '١٨'), isTrue);
  });

  test('الرقم الفارسي يلاقي السورة', () {
    expect(surahMatchesQuery(kahf, '۱۸'), isTrue);
  });

  test('الرقم اللاتيني زي ما هو', () {
    expect(surahMatchesQuery(kahf, '18'), isTrue);
  });

  test('رقم مختلف ما بيلاقيش السورة', () {
    expect(surahMatchesQuery(kahf, '١٩'), isFalse);
  });

  test('البحث بالاسم العربي لسه شغال', () {
    expect(surahMatchesQuery(kahf, 'الكهف'), isTrue);
  });
}

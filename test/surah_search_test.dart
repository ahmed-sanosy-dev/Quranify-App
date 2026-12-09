import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/services/surah_search.dart';

void main() {
  final fatihah = Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');
  final kahf = Surah(id: 18, title: 'Al-Kahf', arabicTitle: 'الكهف');

  group('FR-35 بحث السور', () {
    test('يطابق الاسم العربي', () {
      expect(surahMatchesQuery(fatihah, 'الفاتحة'), isTrue);
    });

    test('يتجاهل التشكيل', () {
      expect(surahMatchesQuery(fatihah, 'الفَاتِحَة'), isTrue);
    });

    test('يتجاهل المسافات', () {
      expect(surahMatchesQuery(fatihah, 'ال فاتحة'), isTrue);
    });

    test('يوحّد التاء المربوطة والهاء', () {
      expect(surahMatchesQuery(fatihah, 'الفاتحه'), isTrue);
    });

    test('يطابق الاسم الإنجليزي بأي حالة أحرف', () {
      expect(surahMatchesQuery(fatihah, 'fatih'), isTrue);
      expect(surahMatchesQuery(fatihah, 'AL-FATIHAH'), isTrue);
    });

    test('يطابق رقم السورة', () {
      expect(surahMatchesQuery(fatihah, '1'), isTrue);
      expect(surahMatchesQuery(kahf, '18'), isTrue);
      expect(surahMatchesQuery(kahf, '1'), isFalse);
    });

    test('يطابق جزءًا من الاسم العربي', () {
      expect(surahMatchesQuery(kahf, 'كهف'), isTrue);
    });

    test('لا يطابق سورة أخرى', () {
      expect(surahMatchesQuery(kahf, 'الفاتحة'), isFalse);
    });

    test('النص الفارغ يرجع كل السور', () {
      expect(surahMatchesQuery(kahf, '   '), isTrue);
    });
  });
}

// «تشغيل آية آية» لازم يفرق فعلًا في سطح القراءة.
//
// ٢٠ ديسمبر ٢٠٢٦: المفتاح كان في الإعدادات ومش بيتقري في `mushaf_pages_page`
// خالص — كان مفتاح بلا أثر على السطح اللي المستخدم بيقرأ فيه. الاختبار ده
// بيثبّت الفرق: مفعّل ⇒ وقوف عند آخر آية في الصفحة، مقفول ⇒ لآخر السورة.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';

void main() {
  test('مفعّل ⇒ آخر آية في الصفحة', () {
    expect(
      lastAyahForVersePlayback(
        versePlayback: true,
        pageLastAyah: 5,
        surahAyahCount: 286,
      ),
      5,
    );
  });

  test('مقفول ⇒ آخر آية في السورة', () {
    expect(
      lastAyahForVersePlayback(
        versePlayback: false,
        pageLastAyah: 5,
        surahAyahCount: 286,
      ),
      286,
    );
  });

  test('مقفول وعدد آيات السورة مش معروف ⇒ يفضل على آخر آية في الصفحة', () {
    expect(
      lastAyahForVersePlayback(
        versePlayback: false,
        pageLastAyah: 7,
        surahAyahCount: 0,
      ),
      7,
    );
  });
}

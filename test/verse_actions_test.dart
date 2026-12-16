// إجراءات الآية: الدوال اللي بتشتغل من غير واجهة.
//
// ١٦ ديسمبر ٢٠٢٦: البطاقة `VerseActionsSheet` اتشالت — كانت كود ميت (صفر
// إشارة بره ملفها)، وتغطيتها اتنقلت لـ`verse_options_card` في `02e3f10`
// (`test/verse_options_actions_test.dart`). اللي بيفضل هنا الدوال المصدَّرة
// اللي الصفحات بتناديها فعلًا.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/verse_actions_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  const verse = QuranVerse(
    surah: 2,
    ayah: 255,
    uthmani: 'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلۡحَىُّ ٱلۡقَيُّومُ',
    simple: 'الله لا اله الا هو الحي القيوم',
  );

  test('نص المشاركة فيه الآية واسم السورة ورقم الآية', () {
    final text = verseShareText(verse: verse, surahName: 'البقرة');
    expect(text, contains(verse.uthmani));
    expect(text, contains('البقرة'));
    expect(text, contains('٢٥٥'));
  });
}

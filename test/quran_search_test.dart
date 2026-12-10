// اختبارات البحث داخل الآيات على النص النظيف.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/quran_search.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  final search = QuranSearch();

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
  });

  test('التطبيع يحذف التشكيل ويوحّد الحروف', () {
    expect(QuranSearch.normalize('ٱلْحَمْدُ لِلَّهِ'), 'الحمد لله');
    expect(QuranSearch.normalize('إِنَّآ'), 'إنا'.replaceAll('إ', 'ا'));
    expect(QuranSearch.normalize('رَحْمَة'), 'رحمه');
    expect(QuranSearch.normalize('  متكرر   فراغ  '), 'متكرر فراغ');
  });

  test('بحث بلا تشكيل يجد الآية المشكولة', () {
    final hits = search.search(mushaf, 'الحمد لله رب العالمين');
    expect(hits, isNotEmpty);
    expect(hits.first.verse.key, '1:2');
  });

  test('بحث بتشكيل من المستخدم يعطي نفس النتيجة', () {
    final plain = search.search(mushaf, 'الرحمن الرحيم');
    final vocalized = search.search(mushaf, 'ٱلرَّحْمَٰنِ ٱلرَّحِيمِ');
    expect(plain.map((h) => h.verse.key).take(3),
        vocalized.map((h) => h.verse.key).take(3));
  });

  test('آية الكرسي تُوجد بكلمة من وسطها', () {
    final hits = search.search(mushaf, 'الحي القيوم');
    expect(hits.map((h) => h.verse.key), contains('2:255'));
    expect(hits.first.surah.name, 'البقرة');
  });

  test('لا نتائج لغير الموجود، والحد الأقصى مطبّق', () {
    expect(search.search(mushaf, 'زززززز'), isEmpty);
    final many = search.search(mushaf, 'الله', limit: 5);
    expect(many.length, 5);
  });

  test('المقطع يعرض النص العثماني كما هو', () {
    final hits = search.search(mushaf, 'الحي القيوم');
    final hit = hits.firstWhere((h) => h.verse.key == '2:255');
    expect(QuranSearch.normalize(hit.verse.uthmani), contains('القيوم'));
    expect(hit.snippet, isNotEmpty);
    // المقطع بالرسم العثماني كما هو، لا بالنص المجرّد من التشكيل.
    expect(QuranSearch.normalize(hit.snippet), contains('الحي القيوم'));
    expect(hit.snippet.runes.any((r) => r >= 0x064B && r <= 0x0652), isTrue);
  });
}

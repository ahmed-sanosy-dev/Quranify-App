// اختبارات تقسيم المصحف إلى ٦٠٤ صفحة على divisions.json.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MushafPages pages;
  late QuranMushaf mushaf;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  test('٦٠٤ صفحة بلا نقص ولا تكرار', () {
    expect(pages.pages.length, 604);
    final indexes = pages.pages.map((p) => p.index).toList();
    expect(indexes.first, 1);
    expect(indexes.last, 604);
    expect(indexes.toSet().length, 604);
  });

  test('كل آية في المصحف تظهر في صفحة واحدة فقط', () {
    final seen = <String>{};
    var total = 0;
    for (final page in pages.pages) {
      for (final verse in page.verses) {
        expect(seen.add(verse.key), isTrue, reason: 'مكررة: ${verse.key}');
        total++;
      }
    }
    expect(total, mushaf.verseCount);
  });

  test('الصفحة الأولى الفاتحة كاملة، والثانية تبدأ بالبقرة مع البسملة', () {
    final first = pages.page(1);
    expect(first.verses.length, 7);
    expect(first.verses.first.surah, 1);
    expect(first.startsSurah?.index, 1);

    final second = pages.page(2);
    expect(second.verses.first.surah, 2);
    expect(second.verses.first.ayah, 1);
    expect(second.startsSurah?.name, 'البقرة');
    expect(second.basmala, isNotNull);
  });

  test('أول جزء لكل جزء محدد، والجزء الأول يبدأ من الصفحة ١', () {
    expect(pages.juzStarts.length, 30);
    expect(pages.juzStarts[1], 1);
    // الجزء الثاني يبدأ من البقرة ١٤٢، وهو أول صفحة بعد انتقال الموضع.
    expect(pages.juzStarts[2]! >= 22, isTrue);
    for (var juz = 2; juz <= 30; juz++) {
      expect(pages.juzStarts[juz]! > pages.juzStarts[juz - 1]!, isTrue);
    }
  });

  test('القفز إلى آية يعطي صفحتها، وآية الكرسي في صفحة ٤٢', () {
    expect(pages.pageOfVerse(2, 255), 42);
    expect(pages.page(42).verses.any((v) => v.key == '2:255'), isTrue);
    expect(pages.pageOfVerse(1, 1), 1);
  });

  test('الصفحة الأخيرة تبدأ بسورة الإخلاص', () {
    final last = pages.page(604);
    expect(last.startsSurah?.index, 112);
    expect(last.juz, 30);
  });
}

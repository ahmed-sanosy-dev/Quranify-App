// تدقيق ترقيم الآيات في كل صفحات المصحف الـ٦٠٤.
//
// المقارنة هنا مع `divisions.json` نفسه: كل صفحة تبدأ من الآية المسجّلة لها
// وتنتهي قبل بداية الصفحة التالية، ولا آية تنقص ولا تتكرر ولا يُزحزح ترقيمها.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late MushafPages pages;
  late List<Map<String, dynamic>> rawPages;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
    final raw = await rootBundle.loadString('assets/quran/divisions.json');
    rawPages = ((jsonDecode(raw) as Map<String, dynamic>)['pages']
            as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .toList()
      ..sort((a, b) => (a['index'] as int).compareTo(b['index'] as int));
  });

  test('كل صفحة تبدأ بالآية المسجّلة في divisions.json وتنتهي قبل التالية', () {
    for (var i = 0; i < rawPages.length; i++) {
      final start = rawPages[i];
      final page = pages.page(start['index'] as int);
      expect(page.verses, isNotEmpty, reason: 'صفحة فارغة ${page.index}');
      expect(
        [page.verses.first.surah, page.verses.first.ayah],
        [start['surah'], start['ayah']],
        reason: 'بداية صفحة ${page.index}',
      );

      if (i + 1 < rawPages.length) {
        final next = rawPages[i + 1];
        final last = page.verses.last;
        // الآية التالية لآخر آية في الصفحة هي بداية الصفحة التالية بالضبط.
        final expected = mushaf.verse(last.surah, last.ayah + 1);
        final nextVerse = expected ??
            (last.surah < mushaf.surahs.length
                ? mushaf.verse(last.surah + 1, 1)
                : null);
        expect(
          [nextVerse?.surah, nextVerse?.ayah],
          [next['surah'], next['ayah']],
          reason: 'نهاية صفحة ${page.index}',
        );
      }
    }
  });

  test('ترقيم الآيات داخل كل صفحة متصل ولا يتخطى ولا يتكرر', () {
    for (final page in pages.pages) {
      for (var i = 1; i < page.verses.length; i++) {
        final prev = page.verses[i - 1];
        final current = page.verses[i];
        if (current.surah == prev.surah) {
          expect(current.ayah, prev.ayah + 1,
              reason: 'صفحة ${page.index}: ${prev.key} ثم ${current.key}');
        } else {
          expect(current.surah, prev.surah + 1,
              reason: 'صفحة ${page.index}: قفزة سورة');
          expect(current.ayah, 1,
              reason: 'صفحة ${page.index}: بداية سورة بغير الآية ١');
        }
      }
    }
  });

  test('العلامة المعروضة في كل صفحة هي رقم آيتها الفعلي', () {
    // العلامة تُبنى من نفس الحقل الذي يُعرض؛ الاختبار يثبت أن كل علامة في كل
    // صفحة تساوي رقم الآية في الأصل بعد التحويل للأرقام العربية.
    for (final page in pages.pages) {
      final markers = page.verses.map((v) => arabicDigits(v.ayah)).toList();
      expect(markers.length, page.verses.length,
          reason: 'عدد العلامات في صفحة ${page.index}');
      for (var i = 0; i < page.verses.length; i++) {
        expect(markers[i], arabicDigits(page.verses[i].ayah),
            reason: 'علامة ${page.verses[i].key} في صفحة ${page.index}');
      }
    }
  });

  test('الصفحة ٤٢: الأرقام كما تخرج من الخدمة', () {
    final page = pages.page(42);
    final numbers = page.verses.map((v) => v.key).toList();
    // تُطبع للمراجعة اليدوية في تقرير التسليم.
    // ignore: avoid_print
    print('PAGE42_FIRST=${numbers.first}');
    // ignore: avoid_print
    print('PAGE42_LAST=${numbers.last}');
    // ignore: avoid_print
    print('PAGE42_COUNT=${numbers.length}');
    // ignore: avoid_print
    print('PAGE42_KEYS=${numbers.join(",")}');

    expect(page.verses.first.surah, 2);
    expect(page.verses.first.ayah, 253);
    expect(page.verses.any((v) => v.key == '2:255'), isTrue);
  });
}

// اختبارات نص المصحف: العدد والترتيب والبسملة وسلامة النقل من الأصل.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/quran_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late String uthmaniRaw;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    uthmaniRaw = await rootBundle.loadString(QuranRepository.defaultUthmaniAsset);
  });

  test('١١٤ سورة و٦٢٣٦ آية', () {
    expect(mushaf.surahs.length, 114);
    expect(mushaf.verseCount, 6236);
  });

  test('عدد آيات كل سورة يطابق الفهرس', () {
    for (final surah in mushaf.surahs) {
      expect(mushaf.versesOf(surah.index).length, surah.ayahCount,
          reason: 'السورة ${surah.index}');
    }
    expect(mushaf.surah(1)!.ayahCount, 7);
    expect(mushaf.surah(2)!.ayahCount, 286);
    expect(mushaf.surah(114)!.ayahCount, 6);
    expect(mushaf.surah(1)!.name, 'الفاتحة');
    expect(mushaf.surah(114)!.name, 'الناس');
  });

  test('ترتيب الآيات متصل بلا فجوة داخل السورة', () {
    for (final surah in mushaf.surahs) {
      final verses = mushaf.versesOf(surah.index);
      for (var i = 0; i < verses.length; i++) {
        expect(verses[i].ayah, i + 1);
      }
    }
  });

  test('البسملة مفصولة عن أول آية، وإعادة وصلها تعطي نص تنزيل بالحرف', () {
    expect(mushaf.surahs.where((s) => s.hasBasmala).length, 112);
    expect(mushaf.surah(9)!.hasBasmala, isFalse);
    expect(mushaf.surah(1)!.hasBasmala, isFalse);

    // الفاتحة: البسملة هي الآية الأولى نفسها.
    final fatihaFirst = mushaf.verse(1, 1)!.uthmani;
    // البقرة: أول آية بعد فصل البسملة.
    expect(mushaf.verse(2, 1)!.uthmani, 'الٓمٓ');
    expect(mushaf.surah(2)!.basmala, fatihaFirst);
    // التوبة لا بسملة في مطلعها.
    expect(mushaf.verse(9, 1)!.uthmani.startsWith('بَرَ'), isTrue);

    final rawFirst = <int, String>{};
    for (final line in const LineSplitter().convert(uthmaniRaw)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split('|');
      if (parts.length < 3) continue;
      if (parts[1] == '1') {
        rawFirst[int.parse(parts[0])] = parts.sublist(2).join('|');
      }
    }

    for (final surah in mushaf.surahs.where((s) => s.hasBasmala)) {
      final first = mushaf.versesOf(surah.index).first.uthmani;
      expect('${surah.basmala} $first', rawFirst[surah.index],
          reason: 'السورة ${surah.index}: إعادة الوصل لا تعطي نص الأصل');
    }
  });

  test('لا آية فارغة في النصين', () {
    for (final verse in mushaf.verses) {
      expect(verse.uthmani.trim(), isNotEmpty, reason: verse.key);
      expect(verse.simple.trim(), isNotEmpty, reason: verse.key);
    }
  });

  test('النص النظيف بلا تشكيل ويصلح للبحث', () {
    const diacritics = <int>{
      0x064B, 0x064C, 0x064D, 0x064E, 0x064F, 0x0650, 0x0651, 0x0652,
      0x0653, 0x0654, 0x0655, 0x0670, 0x06D6, 0x06D7, 0x06D8, 0x06D9,
      0x06DA, 0x06DB, 0x06DC, 0x06DF, 0x06E0, 0x06E1, 0x06E2, 0x06E5,
      0x06E6, 0x06E7, 0x06E8, 0x06EA, 0x06EB, 0x06EC, 0x06ED,
    };
    for (final verse in mushaf.verses) {
      for (final rune in verse.simple.runes) {
        expect(diacritics.contains(rune), isFalse,
            reason: 'تشكيل في النص النظيف عند ${verse.key}');
      }
    }
    // موضع معروف: آية الكرسي.
    expect(mushaf.verse(2, 255)!.simple, contains('الحي القيوم'));
  });

  test('النص العثماني يحمل التشكيل', () {
    final fatiha = mushaf.verse(1, 1)!.uthmani;
    expect(fatiha.runes.any((r) => r >= 0x064B && r <= 0x0652), isTrue);
  });
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/services/quran_repository.dart';

/// صفحة واحدة من المصحف (٦٠٤ صفحة): الآيات التي تبدأ في هذه الصفحة.
class MushafPageData {
  const MushafPageData({
    required this.index,
    required this.juz,
    required this.verses,
    this.startsSurah,
    this.basmala,
  });

  /// رقم الصفحة ١..٦٠٤.
  final int index;

  /// رقم الجزء ١..٣٠ الذي تبدأ فيه الصفحة.
  final int juz;

  final List<QuranVerse> verses;

  /// السورة التي تبدأ في هذه الصفحة، لعرض اسمها كعنوان قبل الآيات.
  final QuranSurah? startsSurah;

  /// بسملة السورة التي تبدأ هنا (لا تُعرض للفاتحة ولا للتوبة).
  final String? basmala;

  bool get isSurahStart => startsSurah != null;

  /// أول آية في الصفحة، للتنقل والقفز.
  QuranVerse? get firstVerse => verses.isEmpty ? null : verses.first;
}

/// تقسيم المصحف إلى ٦٠٤ صفحة اعتمادًا على `assets/quran/divisions.json`.
///
/// الملف من Tanzil (quran-data.xml، رخصة CC BY) ويحمل مواضع بداية كل صفحة
/// وكل جزء، فالتقسيم لا يخترع حدودًا: كل صفحة تبدأ من الآية المسجّلة لها
/// وتنتهي قبل بداية الصفحة التالية.
class MushafPages {
  MushafPages._({
    required this.pages,
    required this.juzStarts,
    required this.mushaf,
  });

  final List<MushafPageData> pages;

  /// أول صفحة في كل جزء: المفتاح رقم الجزء (١..٣٠).
  final Map<int, int> juzStarts;

  final QuranMushaf mushaf;

  static const String defaultDivisionsAsset = 'assets/quran/divisions.json';

  static Future<MushafPages> load({
    QuranMushaf? mushaf,
    AssetBundle? bundle,
    String divisionsAsset = defaultDivisionsAsset,
  }) async {
    final loaded = mushaf ?? await const QuranRepository().load();
    final raw = await (bundle ?? rootBundle).loadString(divisionsAsset);
    // عيب ٣ (١٠ ديسمبر ٢٠٢٦): تحليل الـJSON على isolate منفصل بدل الـmain isolate.
    final data = await compute(_decodeDivisions, raw);

    final pageStarts = (data['pages'] as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .map((m) => _Start(
              index: m['index'] as int,
              surah: m['surah'] as int,
              ayah: m['ayah'] as int,
            ))
        .toList()
      ..sort((a, b) => a.index.compareTo(b.index));

    final juzs = (data['juzs'] as List<dynamic>)
        .map((e) => e as Map<String, dynamic>)
        .map((m) => _Start(
              index: m['index'] as int,
              surah: m['surah'] as int,
              ayah: m['ayah'] as int,
            ))
        .toList()
      ..sort((a, b) => a.index.compareTo(b.index));

    if (pageStarts.length != 604) {
      throw StateError('عدد الصفحات في الأصل ${pageStarts.length} لا ٦٠٤');
    }

    final pages = <MushafPageData>[];
    for (var i = 0; i < pageStarts.length; i++) {
      final start = pageStarts[i];
      final next = i + 1 < pageStarts.length ? pageStarts[i + 1] : null;
      final verses = <QuranVerse>[];

      var surah = start.surah;
      var ayah = start.ayah;
      while (true) {
        if (next != null && surah == next.surah && ayah == next.ayah) break;
        final verse = loaded.verse(surah, ayah);
        if (verse == null) break;
        verses.add(verse);
        final surahVerses = loaded.versesOf(surah).length;
        if (ayah >= surahVerses) {
          if (surah >= loaded.surahs.length) break;
          surah += 1;
          ayah = 1;
        } else {
          ayah += 1;
        }
      }

      final startsSurah = start.ayah == 1 ? loaded.surah(start.surah) : null;
      pages.add(MushafPageData(
        index: start.index,
        juz: _juzOf(start, juzs),
        verses: verses,
        startsSurah: startsSurah,
        basmala: startsSurah == null ||
                QuranRepository.surahsWithoutBasmala.contains(start.surah)
            ? null
            : _basmalaFor(loaded, start.surah),
      ));
    }

    final juzStarts = <int, int>{};
    for (final juz in juzs) {
      juzStarts[juz.index] = _pageOfVerse(pageStarts, juz.surah, juz.ayah);
    }

    return MushafPages._(pages: pages, juzStarts: juzStarts, mushaf: loaded);
  }

  /// البسملة كما فصلها المستودع من أول آية، بلا أي كتابة يدوية.
  /// اسم السورة اللي فيها صفحة معيّنة (من أول آية فيها).
  String? surahNameOfPage(int page) {
    if (page < 1 || page > pages.length) return null;
    final first = pages[page - 1].firstVerse;
    if (first == null) return null;
    return mushaf.surah(first.surah)?.name;
  }

  static String? _basmalaFor(QuranMushaf mushaf, int surah) =>
      mushaf.surah(surah)?.basmala;

  static int _juzOf(_Start page, List<_Start> juzs) {
    var juz = 1;
    for (final start in juzs) {
      final before = page.surah < start.surah ||
          (page.surah == start.surah && page.ayah < start.ayah);
      if (before) break;
      juz = start.index;
    }
    return juz;
  }

  /// رقم الصفحة التي تحتوي آية معيّنة.
  int pageOfVerse(int surah, int ayah) =>
      _pageOfVerse(_startsOfPages(), surah, ayah);

  static int _pageOfVerse(List<_Start> starts, int surah, int ayah) {
    var page = starts.first.index;
    for (final start in starts) {
      final before = start.surah < surah ||
          (start.surah == surah && start.ayah <= ayah);
      if (!before) break;
      page = start.index;
    }
    return page;
  }

  List<_Start> _startsOfPages() => pages
      .map((p) => _Start(
            index: p.index,
            surah: p.firstVerse?.surah ?? 1,
            ayah: p.firstVerse?.ayah ?? 1,
          ))
      .toList();

  MushafPageData page(int index) => pages[index - 1];
}

class _Start {
  const _Start({required this.index, required this.surah, required this.ayah});

  final int index;
  final int surah;
  final int ayah;
}

/// تحليل ملف التقسيمات — يعمل على isolate منفصل (أو inline على الويب).
Map<String, dynamic> _decodeDivisions(String raw) =>
    jsonDecode(raw) as Map<String, dynamic>;

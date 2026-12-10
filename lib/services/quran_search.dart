import 'quran_repository.dart';

/// نتيجة بحث داخل الآيات.
class QuranSearchHit {
  const QuranSearchHit({
    required this.verse,
    required this.surah,
    required this.snippet,
  });

  final QuranVerse verse;
  final QuranSurah surah;

  /// مقطع من الآية حول موضع التطابق، للعرض في قائمة النتائج.
  final String snippet;
}

/// بحث داخل الآيات على النص النظيف (بلا تشكيل).
///
/// البحث لا يعتمد على تشكيل المستخدم: «الحمد» و«ٱلْحَمْدُ» يعطيان نفس النتيجة،
/// لأن المقارنة تجري على نص مطبَّع. النص المعروض يبقى النص العثماني كما هو.
class QuranSearch {
  QuranSearch();

  /// نسخة مطبّعة من نص كل آية، تُحسب مرة واحدة لكل مصحف.
  final Map<QuranMushaf, List<String>> _cache =
      <QuranMushaf, List<String>>{};

  List<String> _normalizedVerses(QuranMushaf mushaf) =>
      _cache.putIfAbsent(
        mushaf,
        () => mushaf.verses
            .map((verse) => QuranSearch.normalize(verse.simple))
            .toList(growable: false),
      );

  /// أقصى عدد نتائج افتراضيًا.
  static const int defaultLimit = 60;

  /// يطبّع النص العربي للمقارنة: يحذف التشكيل والتطويل ويوحّد الألف والياء والتاء.
  static String normalize(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune >= 0x064B && rune <= 0x065F) continue; // تشكيل
      if (rune == 0x0670) continue; // ألف خنجرية
      if (rune >= 0x06D6 && rune <= 0x06ED) continue; // علامات وقف ومد
      if (rune == 0x0640) continue; // تطويل
      final normalized = switch (rune) {
        0x0622 || 0x0623 || 0x0625 || 0x0671 => 0x0627, // آ أ إ ٱ → ا
        0x0649 => 0x064A, // ى → ي
        0x0624 => 0x0648, // ؤ → و
        0x0626 => 0x064A, // ئ → ي
        0x0629 => 0x0647, // ة → ه
        _ => rune,
      };
      buffer.writeCharCode(normalized);
    }
    return buffer
        .toString()
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }

  List<QuranSearchHit> search(
    QuranMushaf mushaf,
    String query, {
    int limit = defaultLimit,
  }) {
    final needle = normalize(query);
    if (needle.length < 2) return const <QuranSearchHit>[];

    final normalized = _normalizedVerses(mushaf);
    final hits = <QuranSearchHit>[];
    for (var i = 0; i < normalized.length; i++) {
      if (hits.length >= limit) break;
      final verse = mushaf.verses[i];
      final haystack = normalized[i];
      final at = haystack.indexOf(needle);
      if (at < 0) continue;
      final surah = mushaf.surah(verse.surah);
      if (surah == null) continue;
      hits.add(
        QuranSearchHit(
          verse: verse,
          surah: surah,
          snippet: _snippet(verse.uthmani, haystack, at, needle.length),
        ),
      );
    }
    return hits;
  }

  /// مقطع من النص العثماني حول موضع التطابق.
  ///
  /// موضع التطابق يُحسب على النص المطبّع، ثم يُترجم إلى رقم الكلمة نفسها في
  /// النص العثماني، فيُعرض المقطع بالرسم العثماني كما هو لا بلا تشكيل.
  static String _snippet(
    String uthmani,
    String normalizedSimple,
    int at,
    int needleLength,
  ) {
    const context = 4;
    final wordOfMatch = normalizedSimple.substring(0, at).split(' ').length - 1;
    final matchWords =
        normalizedSimple.substring(at, at + needleLength).split(' ').length;
    final words = uthmani.split(' ');
    final start = (wordOfMatch - context).clamp(0, words.length);
    final end = (wordOfMatch + matchWords + context).clamp(0, words.length);
    final head = start > 0 ? '… ' : '';
    final tail = end < words.length ? ' …' : '';
    return '$head${words.sublist(start, end).join(' ')}$tail';
  }
}

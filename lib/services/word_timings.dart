import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:quran_fi/services/api.dart';

/// توقيت كلمة واحدة جوه صوت الآية الواحدة.
///
/// البداية والنهاية بالنسبة لصوت الآية نفسه (مش للسورة)، بالمللي ثانية.
class VerseWordTiming {
  const VerseWordTiming({
    required this.word,
    required this.startMs,
    required this.endMs,
  });

  /// ترتيب الكلمة في الآية: ١ = أول كلمة.
  final int word;
  final int startMs;
  final int endMs;

  @override
  String toString() => 'كلمة $word: $startMs–$endMs';
}

/// مسار التوقيتات على نفس خادم التطبيق (qdc) — هو اللي بيبعت `segments` لكل
/// كلمة، حاجة v4 مابيبعتهاش.
const String kWordTimingsBase = 'https://api.quran.com/api/qdc';

/// كاش: لكل (قارئ، سورة) بنجيب جدول السورة مرة واحدة.
final Map<String, Map<String, List<VerseWordTiming>>> _chapterCache =
    <String, Map<String, List<VerseWordTiming>>>{};

/// توقيتات كلمات آية واحدة للقارئ ده.
///
/// قائمة فاضية = القارئ مالوش توقيتات كلمات (أو الآية مش متاحة) — وساعتها
/// المُنادي بيرجع لصوت الكلمة-كلمة الثابت بدل ما يعلّم تخمين.
Future<List<VerseWordTiming>> fetchVerseWordTimings({
  required int reciterId,
  required int surah,
  required int ayah,
  http.Client? client,
  bool useCache = true,
}) async {
  if (surah < 1 || surah > 114 || ayah < 1 || reciterId < 1) {
    return const <VerseWordTiming>[];
  }
  final cacheKey = '$reciterId:$surah';
  var chapter = _chapterCache[cacheKey];
  if (chapter == null || !useCache) {
    final url = Uri.parse(
      '$kWordTimingsBase/audio/reciters/$reciterId/audio_files'
      '?chapter=$surah&segments=true',
    );
    final response = await apiGet(url, client: client);
    if (response.statusCode != 200) return const <VerseWordTiming>[];
    chapter = parseChapterWordTimings(response.body);
    _chapterCache[cacheKey] = chapter;
  }
  return chapter['$surah:$ayah'] ?? const <VerseWordTiming>[];
}

/// القارئ ده ليه توقيتات كلمات؟ (بيتحقق بسورة الفاتحة، ورخيص ومكاش.)
Future<bool> reciterHasWordTimings(int reciterId, {http.Client? client}) async {
  try {
    final timings = await fetchVerseWordTimings(
      reciterId: reciterId,
      surah: 1,
      ayah: 1,
      client: client,
    );
    return timings.isNotEmpty;
  } catch (_) {
    return false;
  }
}

/// تحليل رد الخادم لسورة كاملة: مفتاح كل آية «سورة:آية» وتوقيتاتها بالنسبة
/// لصوت الآية.
///
/// الرد فيه عناصر ناقصة زي `[1]` و`[2]` (كلمة بلا وقت)، ودي بتتخطى — لو
/// حسبناها بالتوقيت هتتلخبط كل الكلمات اللي بعدها.
Map<String, List<VerseWordTiming>> parseChapterWordTimings(String body) {
  final result = <String, List<VerseWordTiming>>{};
  try {
    final decoded = jsonDecode(body);
    final files = decoded is Map ? decoded['audio_files'] : null;
    if (files is! List || files.isEmpty) return result;
    final first = files.first;
    final verses = first is Map ? first['verse_timings'] : null;
    if (verses is! List) return result;
    for (final entry in verses) {
      if (entry is! Map) continue;
      final key = entry['verse_key'];
      final from = entry['timestamp_from'];
      final segments = entry['segments'];
      if (key is! String || from is! num || segments is! List) continue;
      final offset = from.round();
      final words = <VerseWordTiming>[];
      for (final segment in segments) {
        if (segment is! List || segment.length < 3) continue;
        final word = segment[0];
        final start = segment[1];
        final end = segment[2];
        if (word is! num || start is! num || end is! num) continue;
        // بعض المقاطع بتبدأ قبل حد الآية بعشرات المللي ثانية (تلاشي الصوت
        // بين الآيتين). بنقصّها على صفر بدل ما نرمي الكلمة — الكلمة دي
        // بتتسمع في أول صوت الآية، ورميها بيخلّي أول كلمة في الآية من غير
        // توقيت خالص.
        final startMs = start.round() - offset;
        final endMs = end.round() - offset;
        if (endMs <= 0) continue;
        final clampedStart = startMs < 0 ? 0 : startMs;
        if (endMs <= clampedStart) continue;
        words.add(VerseWordTiming(
          word: word.toInt(),
          startMs: clampedStart,
          endMs: endMs,
        ));
      }
      words.sort((a, b) => a.startMs.compareTo(b.startMs));
      if (words.isNotEmpty) result[key] = words;
    }
  } catch (_) {
    return result;
  }
  return result;
}

/// الكلمة اللي صوتها شغّال عند الموضع [position] من صوت الآية.
///
/// قبل أول كلمة أو بعد آخرها بنرجّع أقرب كلمة بدل ما نطفي العلامة في السكتات.
int? wordAtPosition(List<VerseWordTiming> timings, Duration position) {
  if (timings.isEmpty) return null;
  final ms = position.inMilliseconds;
  for (final timing in timings) {
    if (ms >= timing.startMs && ms < timing.endMs) return timing.word;
  }
  if (ms < timings.first.startMs) return timings.first.word;
  return timings.last.word;
}

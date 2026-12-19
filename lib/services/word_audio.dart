import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/ayah_audio.dart' show kAyahAudioCdn;
import 'package:quran_fi/services/audio_endpoints.dart';

/// كلمة واحدة في آية، مع رابط صوتها.
///
/// المصدر: نفس خادم التطبيق (`api.quran.com`)، مسار
/// `verses/by_key/{سورة}:{آية}?words=true&word_fields=text_uthmani,audio_url`.
/// الخادم بيرجّع لكل كلمة مسار نسبي زي `wbw/001_001_001.mp3`، وبنحطه على
/// `verses.quran.com` — نفس الـCDN اللي صوت الآيات عليه.
///
/// ملاحظة مقيسة: صوت الكلمة-كلمة قارئ واحد ثابت في الخادم، فاختيار القارئ في
/// الإعدادات مش بيأثر على الوضع ده (بيأثر على تشغيل الآية كاملة).
class VerseWordAudio {
  const VerseWordAudio({
    required this.position,
    required this.text,
    required this.uri,
  });

  /// ترتيب الكلمة في الآية: ١ = أول كلمة.
  final int position;
  final String text;
  final Uri uri;
}

/// كاش في الذاكرة: الصفحة بتتقري أكتر من مرة في الجلسة، ومفيش داعي نعيد الطلب.
final Map<String, List<VerseWordAudio>> _cache =
    <String, List<VerseWordAudio>>{};

/// كلمات آية واحدة بالترتيب. قائمة فاضية = الآية مش متاحة أو الرد مش مفهوم.
Future<List<VerseWordAudio>> fetchAyahWords({
  required int surah,
  required int ayah,
  http.Client? client,
  bool useCache = true,
}) async {
  if (surah < 1 || surah > 114 || ayah < 1) return const <VerseWordAudio>[];
  // الهارنس بدون شبكة: مفيش فهرس كلمات من الخادم، فالتلاوة بترجع لصوت الآية.
  if (AudioEndpoints.hasOverride) return const <VerseWordAudio>[];
  final key = '$surah:$ayah';
  final cached = _cache[key];
  if (useCache && cached != null) return cached;
  final url = Uri.parse(
    '$baseURL/verses/by_key/$key?words=true&word_fields=text_uthmani,audio_url',
  );
  final response = await apiGet(url, client: client);
  if (response.statusCode != 200) return const <VerseWordAudio>[];
  final words = parseAyahWords(response.body);
  _cache[key] = words;
  return words;
}

/// تحليل رد الخادم: كلمات الآية بس، من غير علامة رقم الآية في آخرها.
List<VerseWordAudio> parseAyahWords(String body) {
  try {
    final decoded = jsonDecode(body);
    final verse = decoded is Map ? decoded['verse'] : null;
    final raw = verse is Map ? verse['words'] : null;
    if (raw is! List) return const <VerseWordAudio>[];
    final words = <VerseWordAudio>[];
    for (final item in raw) {
      if (item is! Map) continue;
      // الخادم بيحط علامة نهاية الآية كعنصر اسمه `end` — مش كلمة.
      if ((item['char_type_name'] as String?) != 'word') continue;
      final position = item['position'];
      final text = item['text_uthmani'] as String? ?? item['text'] as String?;
      final path = item['audio_url'] as String?;
      if (position is! int || text == null || path == null || path.isEmpty) {
        continue;
      }
      words.add(VerseWordAudio(
        position: position,
        text: text,
        uri: Uri.parse('$kAyahAudioCdn/$path'),
      ));
    }
    return words;
  } catch (_) {
    return const <VerseWordAudio>[];
  }
}

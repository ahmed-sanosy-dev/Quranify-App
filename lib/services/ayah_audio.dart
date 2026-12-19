import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/audio_endpoints.dart';

/// رابط صوت آية واحدة (للتشغيل آية-آية).
///
/// المصدر: نفس خادم التطبيق (`api.quran.com`)، مسار
/// `recitations/{id}/by_ayah/{surah}:{ayah}`. بيرجّع مسار نسبي زي
/// `Alafasy/mp3/002255.mp3`، وبنحطه على `verses.quran.com`.
///
/// بيرجع null لو الآية مش متاحة للقارئ ده (بعض القُرّاء عندهم سور كاملة بس)،
/// فالمُنادي يعرض رسالة بدل ما يعلّق التحميل.
const String kAyahAudioCdn = 'https://verses.quran.com';

Future<Uri?> fetchAyahAudioUrl({
  required int recitationId,
  required int surah,
  required int ayah,
  http.Client? client,
}) async {
  if (surah < 1 || surah > 114 || ayah < 1) return null;
  if (AudioEndpoints.hasOverride) {
    return Uri.parse(AudioEndpoints.ayahUrl(surah, ayah));
  }
  final url = Uri.parse(
    '$baseURL/recitations/$recitationId/by_ayah/$surah:$ayah',
  );
  final response = await apiGet(url, client: client);
  if (response.statusCode != 200) return null;
  try {
    final files = jsonDecode(response.body)['audio_files'];
    if (files is! List || files.isEmpty) return null;
    final path = (files.first as Map)['url'] as String?;
    if (path == null || path.isEmpty) return null;
    return Uri.parse('$kAyahAudioCdn/$path');
  } catch (_) {
    return null;
  }
}

// تحقق حقيقي من مصدر mp3quran: نداء شبكة فعلي بلا أي مصادقة.
// التشغيل: dart run tool/verify_mp3quran.dart
import 'dart:io';

import 'package:quran_fi/services/mp3quran_source.dart';

Future<void> main() async {
  final source = Mp3QuranSource(
    directory: () async => Directory.systemTemp.createTemp('tarteel-verify'),
  );

  print('فهرس القراء: ${Mp3QuranSource.recitersEndpoint}');
  final server = await source.serverFor(163);
  print('خادم القارئ 163: $server');

  const surahId = 112;
  final url = Mp3QuranSource.urlFor(server, surahId);
  print('رابط الملف: $url');

  final client = HttpClient();
  final request = await client.getUrl(Uri.parse(url));
  final response = await request.close();
  print('HTTP status: ${response.statusCode}');
  print('content-type: ${response.headers.contentType}');
  print('content-length: ${response.contentLength}');

  var first = <int>[];
  var total = 0;
  await for (final chunk in response) {
    if (first.length < 4) first = [...first, ...chunk].take(4).toList();
    total += chunk.length;
  }
  client.close();
  print('بايتات مستلمة: $total');
  print('أول ٤ بايتات: ${first.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ')}'
      ' (${String.fromCharCodes(first)})');

  var last = 0;
  await for (final progress in source.start(surahId: surahId, reciterId: 163)) {
    last = progress.receivedBytes;
  }
  final file = await source.fileFor(surahId, 163);
  final size = await file.length();
  print('المصدر نزّل $last بايت إلى ${file.path} (حجم الملف على القرص: $size)');
  exit(0);
}

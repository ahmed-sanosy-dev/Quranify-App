// اختبار تكامل على الشبكة الحقيقية (mp3quran) — متخطّى افتراضيًا.
//
// التشغيل:
//   flutter test test/integration/mp3quran_live_test.dart \
//     --dart-define=TARTEEL_LIVE_NETWORK=true
//
// الهدف: دليل شبكة حقيقي (مش خادم وهمي) إن التنزيل بيكمل باستئناف Range.
// عيب R6 (١١ ديسمبر ٢٠٢٦): كل اختبارات التنزيل كانت بخادم وهمي.
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:http/http.dart' as http;
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bool kLiveNetwork = bool.fromEnvironment('TARTEEL_LIVE_NETWORK');

class _RecordingClient extends http.BaseClient {
  _RecordingClient(this._inner);

  final http.Client _inner;
  final List<http.BaseRequest> requests = <http.BaseRequest>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    requests.add(request);
    return _inner.send(request);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});

  const skipReason =
      'اختبار شبكة حقيقي: شغّله بـ--dart-define=TARTEEL_LIVE_NETWORK=true';

  test('تنزيل حقيقي من mp3quran + استئناف من آخر بايت', () async {
    // flutter_test بيستبدل HttpClient بواحد بيرد ٤٠٠ على أي طلب. هنا بنرجّع
    // العميل الحقيقي لأن الاختبار كله عن الشبكة.
    HttpOverrides.global = null;
    final temp = await Directory.systemTemp.createTemp('tarteel-live');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    const surahId = 112;
    const reciterId = 163;
    final client = _RecordingClient(http.Client());
    final source =
        Mp3QuranSource(client: client, directory: () async => temp);
    final manager = DownloadManager(source: source, isSupported: true);
    addTearDown(manager.dispose);

    final file = await source.fileFor(surahId, reciterId);

    // ١) نجهّز جزءًا نازلًا مسبقًا (١٠٠ كيلوبايت) من نفس الملف الحقيقي.
    const resumeFrom = 100000;
    final seed = await client
        .get(Uri.parse(Mp3QuranSource.urlFor(
            await source.serverFor(reciterId), surahId)),
            headers: <String, String>{'Range': 'bytes=0-${resumeFrom - 1}'});
    expect(seed.statusCode, 206, reason: 'الخادم لازم يدعم Range');
    await file.writeAsBytes(seed.bodyBytes);
    expect(await file.length(), resumeFrom);
    final total = int.parse(
        RegExp(r'/(\d+)$').firstMatch(seed.headers['content-range']!)!.group(1)!);

    // ٢) التنزيل من المدير: لازم يطلب الباقي بس ويكمّل الملف.
    client.requests.clear();
    await manager.enqueue(surahId: surahId, reciterId: reciterId);
    for (var i = 0; i < 200; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (manager.tasks.single.status == DownloadStatus.done) break;
    }

    final audioRequest = client.requests
        .where((r) => r.url.toString().endsWith('112.mp3'))
        .toList();
    expect(audioRequest, isNotEmpty, reason: 'لازم يحصل طلب تنزيل حقيقي');
    expect(audioRequest.last.headers['Range'] ?? audioRequest.last.headers['range'],
        'bytes=$resumeFrom-',
        reason: 'الاستئناف لازم يطلب من آخر بايت محفوظ');

    final task = manager.tasks.single;
    expect(task.status, DownloadStatus.done);
    expect(await file.length(), total,
        reason: 'الملف النهائي لازم يساوي الحجم الكلي من الخادم');
  }, skip: kLiveNetwork ? false : skipReason, timeout: const Timeout(Duration(minutes: 3)));
}

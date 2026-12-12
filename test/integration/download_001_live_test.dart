// تنزيل حقيقي من mp3quran لسورة الفاتحة (001) بالقارئ ٧ (العفاسي) — متخطّى
// افتراضيًا لأن الـCI ممكن يبقى بلا شبكة.
//
// التشغيل:
//   flutter test test/integration/download_001_live_test.dart \
//     --dart-define=TARTEEL_LIVE_NETWORK=true
//
// الهدف: رقم ملموس على القرص (حجم الملف) يثبت إن مسار التنزيل سليم من غير
// محاكي أندرويد.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/mp3quran_source.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bool kLiveNetwork = bool.fromEnvironment('TARTEEL_LIVE_NETWORK');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(<String, Object>{});

  const skipReason =
      'اختبار شبكة حقيقي: شغّله بـ--dart-define=TARTEEL_LIVE_NETWORK=true';

  test('ينزّل 001.mp3 للقارئ ٧ ويكتبه على القرص', () async {
    HttpOverrides.global = null;
    final temp = await Directory.systemTemp.createTemp('tarteel-dl001');
    addTearDown(() async {
      if (await temp.exists()) await temp.delete(recursive: true);
    });

    const surahId = 1;
    const reciterId = 7;
    // R2 (١٢ ديسمبر ٢٠٢٦): التنزيل بياخد رابطه من مصدر الاستماع نفسه.
    const tilawa = QuranComTilawaSource();
    final source = Mp3QuranSource(
      directory: () async => temp,
      urlResolver: (reciterId, surahId) => tilawa.urlFor(
        reciterId: reciterId,
        surahNumber: surahId,
      ),
    );
    final manager = DownloadManager(source: source, isSupported: true);
    addTearDown(manager.dispose);

    final file = await source.fileFor(surahId, reciterId);
    // المسار المحلي: <جذر>/audio_v2/<القارئ>/001.mp3
    expect(file.path, endsWith('/audio_v2/7/001.mp3'));

    final listening =
        await tilawa.urlFor(reciterId: reciterId, surahNumber: surahId);
    print('listening=$listening');

    await manager.enqueue(surahId: surahId, reciterId: reciterId);
    // ننتظر لحد ما المهمة تخلص (بحد أقصى ٩٠ ثانية).
    for (var i = 0; i < 900; i++) {
      final task = manager.tasks.firstWhere(
        (t) => t.surahId == surahId && t.reciterId == reciterId,
        orElse: () => throw StateError('المهمة اختفت'),
      );
      if (task.isFinished) break;
      if (task.status == DownloadStatus.failed) {
        fail('التنزيل فشل: ${task.error}');
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }

    expect(await file.exists(), isTrue, reason: 'الملف لازم يكون على القرص');
    final length = await file.length();
    print('disk=${file.path} bytes=$length');
    print('downloadedFrom=${source.lastUrl}');
    // نفس الرابط بالحرف: مش خادم mp3quran اللي كان بيجيب «أحمد سعود».
    expect(source.lastUrl, listening);
    // الحجم المقيس ١٢ ديسمبر ٢٠٢٦ للقارئ ٧: ٨٤٠٤٢٦ بايت. بنتحقق بمدى مش برقم
    // صلب عشان الملف على الـCDN ممكن يتغيّر.
    expect(length, greaterThan(500000),
        reason: 'ملف mp3 كامل، مش صفحة خطأ ولا ملف ناقص');

    // أول ٣ بايتات = ID3
    final head = await file.openRead(0, 3).first;
    expect(String.fromCharCodes(head), 'ID3');
  }, skip: kLiveNetwork ? false : skipReason);
}

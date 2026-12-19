import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/audio_endpoints.dart';
import 'package:quran_fi/services/ayah_audio.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:quran_fi/services/word_audio.dart';

/// تجاوز الهارنس: بدون شبكة على المحاكي، كل صوت لازم يرجع من سيرفر محلي.
void main() {
  tearDown(() {
    AudioEndpoints.debugOverride = null;
    AudioEndpoints.debugMaterializedBase = null;
  });

  test('فرع الهارنس: وضع الملفات المدمجة مفعّل من البناء', () {
    expect(AudioEndpoints.harnessAssets, isFalse);
  });

  test('التجاوز بيوجّه صوت السورة للمصدر المحلي قبل أي نداء شبكة', () async {
    AudioEndpoints.debugOverride = 'http://10.0.2.2:8099/';
    final url = await const QuranComTilawaSource()
        .urlFor(reciterId: 7, surahNumber: 36);
    expect(url, 'http://10.0.2.2:8099/surah/36.mp3');
  });

  test('getRecitionUrl بيوجّه للمصدر المحلي', () async {
    AudioEndpoints.debugOverride = 'http://10.0.2.2:8099';
    expect(await getRecitionUrl(7, 1), 'http://10.0.2.2:8099/surah/1.mp3');
  });

  test('صوت الآية بيوجّه للمصدر المحلي', () async {
    AudioEndpoints.debugOverride = 'http://10.0.2.2:8099';
    final uri = await fetchAyahAudioUrl(recitationId: 7, surah: 2, ayah: 255);
    expect(uri.toString(), 'http://10.0.2.2:8099/ayah/2-255.mp3');
  });

  test('فهرس الكلمات مش بيتطلب من الشبكة وقت التجاوز', () async {
    AudioEndpoints.debugOverride = 'http://10.0.2.2:8099';
    expect(await fetchAyahWords(surah: 1, ayah: 1), isEmpty);
  });

  test('وضع الملفات المدمجة: روابط file بعد النسخ', () {
    AudioEndpoints.debugOverride = AudioEndpoints.assetMode;
    AudioEndpoints.debugMaterializedBase = 'file:///data/app/harness';
    expect(AudioEndpoints.usesAssets, isTrue);
    expect(AudioEndpoints.surahUrl(1), 'file:///data/app/harness/surah/1.mp3');
    // ملف الآية مش موجود في التست، فبيرجع للملف الموجود بدل رابط ميت.
    expect(AudioEndpoints.ayahUrl(1, 2),
        'file:///data/app/harness/ayah/1-1.mp3');
  });

  test('سورة مش مدمجة بترجع للملف الموجود بدل رابط ميت', () {
    AudioEndpoints.debugOverride = AudioEndpoints.assetMode;
    AudioEndpoints.debugMaterializedBase = 'file:///data/app/harness';
    expect(AudioEndpoints.surahUrl(5), 'file:///data/app/harness/surah/1.mp3');
  });

  test('شرطة زايدة في القاعدة ماتعملش // في الرابط', () {
    AudioEndpoints.debugOverride = 'http://10.0.2.2:8099///';
    expect(AudioEndpoints.surahUrl(2), 'http://10.0.2.2:8099/surah/2.mp3');
  });
}

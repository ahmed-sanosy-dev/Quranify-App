// R5 (١١ ديسمبر ٢٠٢٦): «المتابعة للسورة اللي بعدها» بتغيّر العنوان وتسيب
// المدة ٠:٠٠ والصوت واقف. نفس الجذر في «التالي» وتغيير القارئ وفشل الستريم:
// الواجهة بتدّعي تبديل ناجح والمقطع مش متحمّل. الاختبار ده بيثبت إن الحالة
// دي بقت فشل صريح برسالة، مش شاشة ساكتة.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _OkTilawa implements TilawaSource {
  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) async =>
      'https://example.invalid/$reciterId/$surahNumber.mp3';
}

void main() {
  test('مقطع اتغيّر عنوانه وما اتحمّلش (مدة صفر) = فشل صريح بعد ٨ ثواني',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(_OkTilawa());
    final pageManager = PageManager();
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.init();

    await pageManager.playSurah(Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة'));
    // المشغّل الوهمي مش بيعلن أي مدة: نفس حالة «العنوان اتغيّر والمدة صفر».
    handler.mediaItem.add(MediaItem(id: '001', title: 'الفاتحة'));

    expect(pageManager.playbackErrorNotifier.value, isNull,
        reason: 'لسه في مهلة الثمانية ثواني');

    await Future<void>.delayed(const Duration(seconds: 9));

    expect(pageManager.playbackErrorNotifier.value, ApiErrorKind.network,
        reason: 'المستخدم لازم يشوف فشل واضح بدل ٠:٠٠ ساكتة');
  }, timeout: const Timeout(Duration(seconds: 30)));
}

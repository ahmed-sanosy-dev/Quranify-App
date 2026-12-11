// R5 (١١ ديسمبر ٢٠٢٦): «المتابعة للسورة اللي بعدها» بتغيّر العنوان وتسيب
// المدة ٠:٠٠ والصوت واقف. نفس الجذر في «التالي» وتغيير القارئ وفشل الستريم:
// الواجهة بتدّعي تبديل ناجح والمقطع مش متحمّل.
//
// القاعدة: الفشل لما يبقى **صفر تقدّم**، مش لما يعدّي وقت. البقرة ٥٨ ميجا
// على شبكة بطيئة بتاخد دقايق وهي شغالة طبيعي.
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

Future<PageManager> _boot(FakeAudioHandler handler) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(handler);
  if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
  getIt.registerSingleton<TilawaSource>(_OkTilawa());
  final pageManager = PageManager();
  pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  getIt.registerSingleton<PageManager>(pageManager);
  pageManager.init();
  // المراقب بيشتغل لما يكون فيه واجهة بتسمع الفشل (زي main).
  void noop() {}
  pageManager.playbackErrorNotifier.addListener(noop);
  addTearDown(() => pageManager.playbackErrorNotifier.removeListener(noop));
  return pageManager;
}

final Surah fatihah =
    Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');

void main() {
  test('مقطع اتحمّل عنوانه وما فيش أي تقدّم = فشل صريح', () async {
    final handler = FakeAudioHandler();
    final pageManager = await _boot(handler);

    await pageManager.playSurah(fatihah);
    handler.mediaItem.add(MediaItem(id: '001', title: 'الفاتحة'));

    expect(pageManager.playbackErrorNotifier.value, isNull,
        reason: 'لسه في مهلة صفر التقدّم');

    await Future<void>.delayed(const Duration(seconds: 13));

    expect(pageManager.playbackErrorNotifier.value, ApiErrorKind.network,
        reason: 'المستخدم لازم يشوف فشل واضح بدل ٠:٠٠ ساكتة');
  }, timeout: const Timeout(Duration(seconds: 40)));

  test('بطيء بس بيتحمّل (البافر بيتقدّم) = مفيش فشل', () async {
    final handler = FakeAudioHandler();
    final pageManager = await _boot(handler);

    await pageManager.playSurah(fatihah);
    handler.mediaItem.add(MediaItem(id: '001', title: 'الفاتحة'));

    // تحميل بطيء: البافر بيتقدّم كل ثانيتين من غير ما تبقى فيه مدة معروفة.
    var buffered = Duration.zero;
    for (var i = 0; i < 9; i++) {
      await Future<void>.delayed(const Duration(seconds: 2));
      buffered += const Duration(seconds: 30);
      handler.playbackState.add(PlaybackState(
        processingState: AudioProcessingState.buffering,
        bufferedPosition: buffered,
      ));
    }

    expect(pageManager.playbackErrorNotifier.value, isNull,
        reason: 'التحميل شغال — ممنوع نعلن فشل ونعيد من الأول');
  }, timeout: const Timeout(Duration(seconds: 60)));
}

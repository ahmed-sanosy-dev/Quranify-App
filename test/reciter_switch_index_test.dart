// R2/R6 (١١ ديسمبر ٢٠٢٦): تبديل القارئ كان بيرجع لأول عنصر في الطابور
// وبيصفّر الموضع. السبب واحد: فهرس السورة الحالية كان بيتحسب صفر دايمًا.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/notifiers/progress_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _OkTilawa implements TilawaSource {
  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) async =>
      'https://example.invalid/$reciterId/$surahNumber.mp3';
}

MediaItem _item(String id, String title) => MediaItem(
      id: id,
      title: title,
      extras: <String, dynamic>{'url': 'u$id', 'arabicTitle': title},
    );

Future<(PageManager, FakeAudioHandler)> _boot() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final handler = FakeAudioHandler();
  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(handler);
  if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
  getIt.registerSingleton<TilawaSource>(_OkTilawa());
  final pageManager = PageManager();
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  getIt.registerSingleton<PageManager>(pageManager);
  pageManager.currentRecitator.value = Recitator(id: 7, name: 'مشاري');
  pageManager.init();
  return (pageManager, handler);
}

void main() {
  test('موقوف على العنصر التاني + تبديل قارئ → نفس السورة، موقوف، موضع نسبي',
      () async {
    final (pageManager, handler) = await _boot();
    handler.queue.add(<MediaItem>[
      _item('002', 'البقرة'),
      _item('001', 'الفاتحة'),
    ]);
    handler.mediaItem.add(handler.queue.value[1]);
    handler.playbackState.add(PlaybackState(playing: false));
    await Future<void>.delayed(Duration.zero);
    // بعد ما مستمعات العنصر تخلص، بنحط الموضع والمدة الحالية (٢٣ من ٤٦).
    pageManager.progressNotifier.value =
        const ProgressBarState(current: Duration(seconds: 23),
            buffered: Duration.zero, total: Duration(seconds: 46));
    pageManager.playButtonNotifier.value = ButtonState.paused;
    handler.commands.clear();

    await pageManager.changeRecitator(1);

    expect(handler.commands, isNot(contains('play')),
        reason: 'موقوف يفضل موقوف');
    expect(handler.commands, contains('skipToQueueItem:1'),
        reason: 'لازم يقعد على الفاتحة (فهرس ١) مش البقرة (٠)');
    // الموضع النسبي: ٢٣ من ٤٦ = ٥٠٪، فلما تعلن مدة ١٠٠ث لازم seek عند ٥٠ث.
    // المشغّل بيعلن مدة المقطع الجديد على عنصر التشغيل.
    handler.mediaItem.add(MediaItem(
      id: '001',
      title: 'الفاتحة',
      duration: const Duration(seconds: 100),
      extras: <String, dynamic>{'url': 'u001', 'arabicTitle': 'الفاتحة'},
    ));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(handler.seeks, isNotEmpty, reason: 'مفيش seek خالص');
    expect(handler.seeks.last.inSeconds, 50,
        reason: 'النسبة ٥٠٪ من المدة الجديدة (١٠٠ث) = ٥٠ث');
  });
}

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// عيب ع١ (أحمد، ١.٠.٣): شريط الوقت ثابت على ٠٠:٠٠ والتلاوة شغالة.
/// السبب: الواجهة كانت تسمع `AudioService.position` (تيار static مربوط
/// بالمعالج اللي سلّمه `AudioService.init`)، والمعالج بقى مؤجّلًا بعد
/// `a546ca3`. هنا بنثبّت إن الموضع يتحرك من المعالج المسجّل في الواجهة نفسه.
void main() {
  _tests();
}

void _tests() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioHandler handler;
  late PageManager manager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (GetIt.instance.isRegistered<AudioHandler>()) {
      GetIt.instance.unregister<AudioHandler>();
    }
    if (GetIt.instance.isRegistered<PageManager>()) {
      GetIt.instance.unregister<PageManager>();
    }
    handler = FakeAudioHandler();
    GetIt.instance.registerSingleton<AudioHandler>(handler);
    manager = PageManager();
    GetIt.instance.registerSingleton<PageManager>(manager);
    manager.init();
  });

  testWidgets('الموضع يتقدم من playbackState بدون AudioService.init',
      (tester) async {
    handler.mediaItem.add(const MediaItem(
      id: '1',
      title: 't',
      duration: Duration(minutes: 5),
      extras: {'arabicTitle': 'الفاتحة', 'url': 'https://x/1.mp3'},
    ));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(seconds: 10),
      updateTime: DateTime.now(),
      speed: 1.0,
    ));
    // D1: المدة بتيجي من durationStream بس.
    handler.announceDuration(const Duration(minutes: 5));
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(seconds: 2));

    final current = manager.progressNotifier.value.current;
    expect(current.inSeconds, greaterThanOrEqualTo(10),
        reason: 'الشريط لازم يعكس موضع المشغّل، مش ٠٠:٠٠');
    expect(manager.progressNotifier.value.total, const Duration(minutes: 5));
  });

  testWidgets('الضغط على الشريط (seek) يظهر في الموضع وهو متوقف',
      (tester) async {
    handler.mediaItem.add(const MediaItem(
      id: '2',
      title: 't',
      duration: Duration(minutes: 5),
      extras: {'arabicTitle': 'البقرة', 'url': 'https://x/2.mp3'},
    ));
    handler.playbackState.add(PlaybackState(
      playing: false,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(seconds: 90),
      updateTime: DateTime.now(),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    expect(manager.progressNotifier.value.current.inSeconds, 90);
  });
}

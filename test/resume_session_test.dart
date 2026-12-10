import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// عيب ع٢ (أحمد، ١.٠.٣): آخر تشغيل مش بيرجع بعد ما يقفل التطبيق ويفتحه.
/// الموضع كان بيتحفظ لكل سورة، لكن مفيش حاجة بتتذكّر «إيه اللي كنت بتسمعه
/// وفين وقفت» عشان الرئيسية تعرضه. الاختبار ده بيعيد الفتح فعليًا:
/// جلسة تشغيل، وبعدها `PageManager` جديد فوق نفس التخزين.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioHandler handler;
  late PageManager manager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (GetIt.instance.isRegistered<PageManager>()) {
      GetIt.instance.unregister<PageManager>();
    }
    if (GetIt.instance.isRegistered<AudioHandler>()) {
      GetIt.instance.unregister<AudioHandler>();
    }
    handler = FakeAudioHandler();
    GetIt.instance.registerSingleton<AudioHandler>(handler);
    manager = PageManager();
    GetIt.instance.registerSingleton<PageManager>(manager);
    manager.init();
  });

  Future<void> pumpFrames(WidgetTester tester, {int frames = 4}) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
  }

  testWidgets('آخر تشغيل يرجع بعد إعادة فتح التطبيق', (tester) async {
    handler.mediaItem.add(const MediaItem(
      id: '002',
      title: 'Al-Baqarah',
      duration: Duration(minutes: 5),
      extras: {'arabicTitle': 'البقرة', 'url': 'https://x/002.mp3'},
    ));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(seconds: 90),
      updateTime: DateTime.now(),
      speed: 1.0,
    ));
    await pumpFrames(tester);

    // إعادة الفتح: مدير جديد، نفس التخزين، مفيش مشغّل شغال.
    GetIt.instance.unregister<PageManager>();
    final reopenedHandler = FakeAudioHandler();
    GetIt.instance.unregister<AudioHandler>();
    GetIt.instance.registerSingleton<AudioHandler>(reopenedHandler);
    final reopened = PageManager();
    GetIt.instance.registerSingleton<PageManager>(reopened);
    reopened.init();
    await pumpFrames(tester, frames: 6);

    final resume = reopened.resumeNotifier.value;
    expect(resume, isNotNull, reason: 'الرئيسية لازم تعرف آخر تشغيل');
    expect(resume!.surahId, 2);
    expect(resume.positionMs, greaterThanOrEqualTo(88000));
    expect(resume.arabicTitle, 'البقرة');
  });

  testWidgets('الاستكمال يشغّل السورة من الموضع المحفوظ', (tester) async {
    handler.mediaItem.add(const MediaItem(
      id: '036',
      title: 'Ya-Sin',
      duration: Duration(minutes: 5),
      extras: {'arabicTitle': 'يس', 'url': 'https://x/036.mp3'},
    ));
    handler.playbackState.add(PlaybackState(
      playing: true,
      processingState: AudioProcessingState.ready,
      updatePosition: const Duration(seconds: 42),
      updateTime: DateTime.now(),
      speed: 1.0,
    ));
    await pumpFrames(tester);

    GetIt.instance.unregister<PageManager>();
    final reopenedHandler = FakeAudioHandler();
    GetIt.instance.unregister<AudioHandler>();
    GetIt.instance.registerSingleton<AudioHandler>(reopenedHandler);
    final reopened = PageManager();
    GetIt.instance.registerSingleton<PageManager>(reopened);
    reopened.init();
    await pumpFrames(tester, frames: 6);
    // القارئ ٩٢ مساره ثابت بلا شبكة، فما نحتاجش اتصالًا في الاختبار.
    // (بنحدده بعد التهيئة لأن التهيئة بتحمّل القارئ الافتراضي.)
    reopened.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');

    await reopened.resumeLast();
    await pumpFrames(tester, frames: 4);

    expect(reopenedHandler.queue.value.first.id, '036',
        reason: 'الاستكمال لازم يفتح نفس السورة');

    // المشغّل الحقيقي بيبلّغ العنصر الجديد؛ ساعتها لازم ينزل لموضع الوقوف.
    reopenedHandler.mediaItem.add(reopenedHandler.queue.value.first
        .copyWith(duration: const Duration(minutes: 5)));
    await pumpFrames(tester, frames: 4);
    expect(reopenedHandler.seeks, isNotEmpty);
    expect(reopenedHandler.seeks.last.inSeconds, closeTo(42, 2));
  });
}

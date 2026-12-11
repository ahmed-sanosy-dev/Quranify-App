// R2 (١١ ديسمبر ٢٠٢٦): قاعدة واحدة لكل فشل في المشغّل.
// قبل كده لو بناء رابط التلاوة فشل (شبكة/سيرفر) الضغطة كانت بتتبلع بصمت:
// مفيش صوت ومفيش رسالة. دلوقتي كل فشل بيوصل للواجهة كرسالة عربية + «جرّب تاني».
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// مصدر تلاوة بيفشل أول مرة (شبكة) وبينجح بعدها.
class _FlakyTilawa implements TilawaSource {
  int calls = 0;

  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) async {
    calls++;
    if (calls == 1) {
      throw const ApiException(ApiErrorKind.network, 'no internet');
    }
    return 'https://example.invalid/$reciterId/$surahNumber.mp3';
  }
}

void main() {
  late FakeAudioHandler handler;
  late _FlakyTilawa source;
  late PageManager pageManager;
  final surah = Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    source = _FlakyTilawa();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(source);
    pageManager = PageManager();
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.init();
  });

  test('فشل بناء الرابط بيطلع رسالة، مش ضغطة ميتة', () async {
    await pageManager.playSurah(surah);

    expect(pageManager.playbackErrorNotifier.value, ApiErrorKind.network,
        reason: 'المستخدم لازم يشوف رسالة عربية بدل السكوت');
    expect(handler.queue.value, isEmpty, reason: 'مفيش صوت اتحط في القائمة');
  });

  test('«جرّب تاني» بيعيد نفس العملية وبينجح', () async {
    await pageManager.playSurah(surah);
    expect(pageManager.playbackErrorNotifier.value, ApiErrorKind.network);

    await pageManager.retryLastAction();

    expect(handler.queue.value.map((i) => i.id), contains('001'),
        reason: 'إعادة المحاولة بتشغّل نفس السورة');
    expect(source.calls, 2);
  });

  test('فشل «التالي» بيطلع رسالة برضه', () async {
    // قائمة فيها السورة الأولى بس، والمصدر بيفشل.
    // أول نداء لبناء الرابط جوه next() هيفشل (calls == 0).
    handler.queue.add(<MediaItem>[
      MediaItem(id: '001', title: 'سورة ١', extras: <String, dynamic>{'url': 'x'}),
    ]);
    handler.mediaItem.add(handler.queue.value.first);

    await pageManager.next();

    expect(pageManager.playbackErrorNotifier.value, ApiErrorKind.network);
    expect(pageManager.isSwitchingTrack.value, isFalse,
        reason: 'الزر ما يفضلش مقفول بعد الفشل');
  });

  test('«التالي»: لو المشغّل ما غيّرش المقطع، بنكمّل من ترتيب المصحف', () async {
    // المشغّل هنا بيردّ على skipToNext من غير ما يغيّر المقطع — نفس اللي
    // بيحصل على الويب. الزر كان يبان ميت وهو «نجح».
    handler.queue.add(<MediaItem>[
      MediaItem(id: '001', title: 'سورة ١', extras: <String, dynamic>{'url': 'a'}),
      MediaItem(id: '002', title: 'سورة ٢', extras: <String, dynamic>{'url': 'b'}),
    ]);
    handler.mediaItem.add(handler.queue.value.first);
    source.calls = 99; // المصدر شغال: إحنا بنختبر مسار التبديل مش الشبكة.

    await pageManager.next();

    expect(handler.commands, contains('skipToNext'));
    expect(handler.commands, contains('skipToQueueItem:1'),
        reason: 'البديل: نكمّل من ترتيب المصحف بدل ما نسكت');
  });

  test('فشل الشبكة بيتعاد لوحده من غير ما المستخدم يدوس', () async {
    await pageManager.playSurah(surah);
    expect(pageManager.playbackErrorNotifier.value, ApiErrorKind.network);
    expect(handler.queue.value, isEmpty);

    // أول فاصل إعادة المحاولة ٣ ثواني.
    await Future<void>.delayed(const Duration(seconds: 4));

    expect(handler.queue.value.map((i) => i.id), contains('001'),
        reason: 'الصوت بيرجع لوحده لما الشبكة ترجع');
    expect(source.calls, greaterThanOrEqualTo(2));
  });

  test('«التالي»: بعد إضافة السورة للطابور لازم يعمل انتقال فعلًا', () async {
    // R2 قاس: الطابور=1، الضغطة بتضيف السورة (الطابور=2) وبعدها صفر سطور —
    // لإن الشرط كان بيقرا لقطة قديمة للطابور (طولها ١) فالانتقال ما اتنفّذش.
    source.calls = 99;
    handler.queue.add(<MediaItem>[
      MediaItem(id: '001', title: 'سورة ١', extras: <String, dynamic>{'url': 'a'}),
    ]);
    handler.mediaItem.add(handler.queue.value.first);

    await pageManager.next();

    expect(handler.queue.value.length, 2, reason: 'السورة التانية اتضافت');
    expect(handler.commands, contains('skipToNext'),
        reason: 'ولازم المشغّل ينتقل للتاني بدل ما يفضل على الأول');
  });

  test('تغيير القارئ والمشغّل موقوف: ما بيبدأش تشغيل، ويفضل على نفس السورة',
      () async {
    source.calls = 99;
    handler.queue.add(<MediaItem>[
      MediaItem(
          id: '001',
          title: 'الفاتحة',
          extras: <String, dynamic>{'url': 'a', 'arabicTitle': 'الفاتحة'}),
      MediaItem(
          id: '002',
          title: 'البقرة',
          extras: <String, dynamic>{'url': 'b', 'arabicTitle': 'البقرة'}),
    ]);
    handler.mediaItem.add(handler.queue.value[1]);
    handler.playbackState.add(PlaybackState(playing: false));
    await Future<void>.delayed(Duration.zero);
    pageManager.playButtonNotifier.value = ButtonState.paused;
    handler.commands.clear();

    await pageManager.changeRecitator(1);

    expect(handler.commands, isNot(contains('play')),
        reason: 'المستخدم موقوف — ممنوع الصوت يبدأ لوحده');
    expect(pageManager.playButtonNotifier.value, ButtonState.paused);
    expect(handler.commands, contains('skipToQueueItem:1'),
        reason: 'يفضل على نفس السورة (البقرة) مش أول الطابور');
  });
}

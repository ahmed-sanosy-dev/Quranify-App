// D1: مدة السورة القديمة كانت بتفضل معروضة لما السورة تتغيّر.
// D2: السحب على شريط التقدّم كان بيغيّر السورة لما الموضع يعدّي مدة السورة.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _FakeTilawa implements TilawaSource {
  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) async =>
      'https://example.invalid/$reciterId/$surahNumber.mp3';
}

MediaItem item(String id, {Duration? duration, int reciter = 1}) => MediaItem(
      id: id,
      title: 'سورة $id',
      duration: duration,
      // هوية المقطع عند الشريط هي الرابط: نفس السورة عند قارئين ليها نفس
      // المعرّف، فالرابط هو اللي بيفرّق.
      extras: <String, dynamic>{
        'url': 'https://example.invalid/$reciter/$id.mp3',
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(_FakeTilawa());
    pageManager = PageManager();
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.init();
  });

  test('D1: مدة العنصر بتتجاهل خالص، والمصدر durationStream بس', () async {
    const baqaraLength = Duration(hours: 2, minutes: 1, seconds: 4);
    handler.queue.add(<MediaItem>[
      item('002', duration: baqaraLength),
      item('001'),
    ]);
    // العنصر بيوصل شايل مدة السورة القديمة (اللي بيحصل فعليًا مع just_audio).
    handler.mediaItem.add(item('002', duration: baqaraLength));
    await Future<void>.delayed(Duration.zero);
    // R6: المشغّل على الويب ما بيعلنش مدة، فمدة المقطع نفسه بتتقبل كأول
    // معلومة متاحة (والمشغّل لو علن بعدها بتبقى هي المرجع).
    expect(pageManager.progressNotifier.value.total, baqaraLength);

    handler.announceDuration(baqaraLength);
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, baqaraLength);

    // الانتقال للفاتحة: العنصر بيوصل شايل مدة البقرة، والمشغّل لسه ما قالش.
    handler.mediaItem.add(item('001', duration: baqaraLength));
    handler.announceDuration(null);
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, Duration.zero,
        reason: 'مدة البقرة ما تفضلش معروضة على الفاتحة');

    // وبعد ما المشغّل يعلن مدة الفاتحة، الشريط ياخدها.
    handler.announceDuration(const Duration(seconds: 46));
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, const Duration(seconds: 46));
  });

  test('D1: تغيير القارئ ما بيسيبش مدة القارئ القديم', () async {
    const afasyFatiha = Duration(seconds: 46);
    const sudaisFatiha = Duration(milliseconds: 34926);
    handler.queue.add(<MediaItem>[item('001', duration: afasyFatiha)]);
    handler.mediaItem.add(item('001', duration: afasyFatiha));
    handler.announceDuration(afasyFatiha);
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, afasyFatiha);

    // نفس السورة بقارئ تاني (رابط تاني): المدة المؤكدة للقارئ الأول ما
    // تفضلش على الشريط، والمدة المعروفة بقت مدة المقطع الجديد.
    handler.queue
        .add(<MediaItem>[item('001', reciter: 2, duration: sudaisFatiha)]);
    handler.mediaItem.add(item('001', reciter: 2, duration: sudaisFatiha));
    handler.announceDuration(null);
    await Future<void>.delayed(Duration.zero);

    expect(pageManager.progressNotifier.value.total, sudaisFatiha,
        reason: 'مدة القارئ القديم ما تفضلش، ومدة المقطع الجديد هي اللي تتحسب');
  });

  test('D2: seek بيتقيّد بالمدة الحقيقية مش بمدة العنصر', () async {
    const baqaraLength = Duration(hours: 2, minutes: 1, seconds: 4);
    handler.queue.add(<MediaItem>[item('001', duration: baqaraLength)]);
    handler.mediaItem.add(item('001', duration: baqaraLength));
    handler.announceDuration(const Duration(seconds: 46));
    await Future<void>.delayed(Duration.zero);

    // المستخدم بيسحب لـ٦٠٪ من الشريط (٦٠٪ من ٤٦ ثانية = ٢٧.٦).
    await pageManager.seek(const Duration(milliseconds: 27600));

    expect(handler.seeks.single, const Duration(milliseconds: 27600));
    expect(pageManager.progressNotifier.value.current,
        const Duration(milliseconds: 27600));
  });

  test('D2: طلب موضع أكبر من المدة بيتقصّر قبل ما يوصل للمشغّل', () async {
    handler.queue.add(<MediaItem>[item('001')]);
    handler.mediaItem.add(item('001'));
    handler.announceDuration(const Duration(seconds: 46));
    await Future<void>.delayed(Duration.zero);

    await pageManager.seek(const Duration(hours: 2));

    expect(handler.seeks.single, const Duration(milliseconds: 45500));
  });

  test('R2-١: زر «التالي» بيشتغل وقائمة التشغيل فيها سورة واحدة', () async {
    handler.queue.add(<MediaItem>[item('001')]);
    handler.mediaItem.add(item('001'));
    await Future<void>.delayed(Duration.zero);

    await pageManager.next();
    await Future<void>.delayed(Duration.zero);

    expect(handler.queue.value.map((i) => i.id), contains('002'),
        reason: 'السورة اللي بعدها بتضاف وتشتغل');
    expect(pageManager.isSwitchingTrack.value, isFalse);
  });

  test('R2-١: «السابق» في أول السورة بيروح للسورة اللي قبلها', () async {
    handler.queue.add(<MediaItem>[item('002')]);
    handler.mediaItem.add(item('002'));
    await Future<void>.delayed(Duration.zero);

    await pageManager.previous();
    await Future<void>.delayed(Duration.zero);

    expect(handler.queue.value.map((i) => i.id), contains('001'));
  });

  test('R2-٥: مؤقّت النوم بيتلغي صريحًا', () async {
    pageManager.setSleepTimer(5);
    expect(pageManager.sleepTimer.value, 5);

    pageManager.cancelSleepTimer();

    expect(pageManager.sleepTimer.value, 0);
    expect(handler.commands, contains('setSleepTimer'));
  });

  test('D2: السحب لـ٦٠٪ على مدة قديمة ما بيعدّيش مدة السورة الحالية',
      () async {
    // ده بالظبط اللي حصل: الشريط بيحسب ٦٠٪ من 2:01:04 = ~٧٢ دقيقة.
    const wrongTotal = Duration(hours: 2, minutes: 1, seconds: 4);
    final dragged = wrongTotal * 0.6;
    final clamped = clampSeekPosition(dragged, const Duration(seconds: 46));

    expect(clamped, lessThan(const Duration(seconds: 46)),
        reason: 'لو طلبنا ٧٢ دقيقة في سورة ٤٦ ثانية المشغّل بيخلّصها وينتقل');
    expect(clamped, const Duration(milliseconds: 45500));
  });

  test('D2: السحب جوه مدة السورة ما بيتغيّرش', () {
    const total = Duration(seconds: 46);
    expect(
      clampSeekPosition(const Duration(seconds: 20), total),
      const Duration(seconds: 20),
    );
  });
}

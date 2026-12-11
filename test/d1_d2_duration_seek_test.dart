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

MediaItem item(String id, {Duration? duration}) => MediaItem(
      id: id,
      title: 'سورة $id',
      duration: duration,
      extras: <String, dynamic>{'url': 'https://example.invalid/$id.mp3'},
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

  test('D1: البقرة (2:01:04) ← الفاتحة: المدة تتصفّر بدل ما تفضل 2:01:04',
      () async {
    const baqaraLength = Duration(hours: 2, minutes: 1, seconds: 4);
    handler.queue.add(<MediaItem>[
      item('002', duration: baqaraLength),
      item('001'),
    ]);
    handler.mediaItem.add(item('002', duration: baqaraLength));
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, baqaraLength);

    // الانتقال للفاتحة: العنصر بيوصل بلا مدة معروفة زي ما بيحصل مع just_audio.
    handler.mediaItem.add(item('001'));
    await Future<void>.delayed(Duration.zero);

    expect(
      pageManager.progressNotifier.value.total,
      isNot(baqaraLength),
      reason: 'مدة البقرة ما تفضلش معروضة على الفاتحة',
    );

    // وبعد ما المشغّل يعلن مدة الفاتحة، الشريط ياخدها.
    handler.mediaItem.add(item('001', duration: const Duration(seconds: 46)));
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, const Duration(seconds: 46));
  });

  test('D1: تغيير القارئ ما بيسيبش مدة القارئ القديم', () async {
    const afasyFatiha = Duration(seconds: 46);
    handler.queue.add(<MediaItem>[item('001', duration: afasyFatiha)]);
    handler.mediaItem.add(item('001', duration: afasyFatiha));
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.progressNotifier.value.total, afasyFatiha);

    // قائمة جديدة بقارئ تاني: نفس السورة بلا مدة معروفة.
    handler.queue.add(<MediaItem>[item('001')]);
    handler.mediaItem.add(item('001'));
    await Future<void>.delayed(Duration.zero);

    expect(pageManager.progressNotifier.value.total, isNot(afasyFatiha));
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

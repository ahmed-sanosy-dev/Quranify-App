// عيب D1: إجمالي المدة كان بيفضل من السورة اللي قبلها، فالشريط يورّي ٠:٤٦ من
// ٢:٠١:٠٤، والسحب عليه بالإجمالي الغلط كان بيقلب السورة (D2).
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

MediaItem surahItem(String id, String title, Duration duration) => MediaItem(
      id: id,
      title: title,
      duration: duration,
      extras: <String, dynamic>{
        'url': 'https://example.invalid/$id.mp3',
        'arabicTitle': title,
      },
    );

void main() {
  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    pageManager.init();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 30));

  test('إجمالي المدة بيتصفّر ويتغيّر مع السورة الجديدة', () async {
    // D1: المدة بتيجي من durationStream بس، ومدة العنصر بتتجاهل.
    handler.mediaItem.add(surahItem('002', 'Al-Baqarah',
        const Duration(hours: 2, minutes: 1, seconds: 4)));
    handler.announceDuration(const Duration(hours: 2, minutes: 1, seconds: 4));
    await settle();
    expect(pageManager.progressNotifier.value.total,
        const Duration(hours: 2, minutes: 1, seconds: 4));

    handler.mediaItem.add(
        surahItem('001', 'Al-Fatihah', const Duration(seconds: 46)));
    handler.announceDuration(const Duration(seconds: 46));
    await settle();

    expect(pageManager.progressNotifier.value.total,
        const Duration(seconds: 46),
        reason: 'الفاتحة لازم تورّي ٠:٤٦ مش ٢:٠١:٠٤');
    expect(pageManager.progressNotifier.value.current, Duration.zero);
  });

  test('سورة مدةها مش معروفة: الشريط يبدأ من صفر بدل مدة السورة القديمة',
      () async {
    handler.mediaItem.add(surahItem('002', 'Al-Baqarah',
        const Duration(hours: 2, minutes: 1, seconds: 4)));
    handler.announceDuration(const Duration(hours: 2, minutes: 1, seconds: 4));
    await settle();

    handler.announceDuration(null);
    handler.mediaItem.add(MediaItem(
      id: '112',
      title: 'Al-Ikhlas',
      extras: <String, dynamic>{
        'url': 'https://example.invalid/112.mp3',
        'arabicTitle': 'الإخلاص',
      },
    ));
    await settle();

    expect(pageManager.progressNotifier.value.total, Duration.zero);
  });
}

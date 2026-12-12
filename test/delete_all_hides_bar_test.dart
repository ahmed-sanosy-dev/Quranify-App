// R2 (١٢ ديسمبر ٢٠٢٦): «حذف الكل» في مشغّل المصحف.
//
// العيب المقيس (run #108): بعد «حذف الكل» الاختبار بيدوّر على الشريط فبيقول
// `Assertion '".*العفاسي.*" is not visible'` — يعني اسم السورة رجع للشريط بعد
// ما القائمة اتمسحت.
//
// السبب: `removeAll` بتفضي الطابور وتصفّر `currentSongTitleNotifier`، بس
// `mediaItem` بيفضل شايل السورة القديمة، و`_listenToChangesInSurah` كان بيعيد
// كتابة العنوان من `mediaItem` بمجرد ما يلاقيه مختلف.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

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
    pageManager.currentRecitator.value =
        Recitator(id: 7, name: 'مشاري راشد العفاسي');
    pageManager.init();
  });

  test('بعد «حذف الكل» اسم السورة ما بيرجعش للشريط', () async {
    const item = MediaItem(
      id: '001',
      title: 'Al-Fatihah',
      artist: 'مشاري راشد العفاسي',
      extras: <String, dynamic>{'arabicTitle': 'الفاتحة', 'url': 'u'},
    );
    handler.queue.add(<MediaItem>[item]);
    handler.mediaItem.add(item);
    await Future<void>.delayed(Duration.zero);
    expect(pageManager.currentSongTitleNotifier.value, 'Al-Fatihah');

    await pageManager.removeAll();
    // المستمع بيقرا mediaItem القديم: لازم يتجاهله لأن الطابور فاضي.
    handler.mediaItem.add(item);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    expect(handler.queue.value, isEmpty);
    expect(pageManager.currentSongTitleNotifier.value, isEmpty,
        reason: 'مفيش سورة شغالة بعد حذف الكل، فالشريط ما يرجعش');
    expect(pageManager.currentSurahArabicTitleNotifier.value, isEmpty);
  });
}

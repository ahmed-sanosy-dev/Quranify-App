// R2 (١٢ ديسمبر ٢٠٢٦): «حذف الكل» في مشغّل المصحف.
//
// العيب المقيس (run #108): بعد «حذف الكل» الاختبار بيدوّر على الشريط فبيقول
// `Assertion '".*العفاسي.*" is not visible'` — يعني اسم السورة رجع للشريط بعد
// ما القائمة اتمسحت.
//
// السبب: `removeAll` بتفضي الطابور وتصفّر `currentSongTitleNotifier`، بس
// `mediaItem` في المشغّل بيفضل شايل السورة القديمة، و`_listenToChangesInSurah`
// كان بيعيد كتابة العنوان منه. الإصلاح: `clear`/`removeAll` بيفضّوا `mediaItem`
// كمان، والمستمع بيمسح العناوين لما `mediaItem` يبقى null.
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

  test('بعد «حذف الكل» مفيش عنصر حالي واسم السورة مش بيرجع للشريط', () async {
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
    expect(pageManager.currentSurahId, 1);

    await pageManager.removeAll();
    await Future<void>.delayed(Duration.zero);

    expect(handler.queue.value, isEmpty);
    expect(handler.mediaItem.value, isNull,
        reason: 'مفيش عنصر حالي بعد حذف الكل — ده اللي كان بيدوّر الشريط');
    expect(pageManager.currentSongTitleNotifier.value, isEmpty,
        reason: 'مفيش سورة شغالة بعد حذف الكل، فالشريط ما يرجعش');
    expect(pageManager.currentSurahArabicTitleNotifier.value, isEmpty);
    expect(pageManager.currentSurahId, isNull);
  });
}

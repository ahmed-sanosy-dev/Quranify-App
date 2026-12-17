// ١٧ ديسمبر ٢٠٢٦: أحمد بعت لقطة من الدرج على v1.0.11 والإشعار مكتوب فيه
// «An-Nisa» و«Mishari Rashid al-'Afasy». العيب في اختيار الحقل:
// `MediaItem.title` كان بياخد `surah.title` (النقل اللاتيني) و
// `MediaItem.artist` كان بياخد `recitator.name` اللاتيني.
//
// الاختبار ده بيمشي مسار التشغيل الحقيقي (`PageManager.playSurah`) وبعدين
// بيفتّش **كل** عنصر المشغّل استلمه: أي حرف لاتيني في title/artist/album = فشل.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/download_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/just_audio_ordering_handler.dart';

class _SilentSource implements DownloadSource {
  @override
  Stream<DownloadProgress> start(
          {required int surahId, required int reciterId}) =>
      const Stream<DownloadProgress>.empty();

  @override
  Future<void> cancel({required int surahId, required int reciterId}) async {}
}

class _FixedTilawa implements TilawaSource {
  @override
  Future<String> urlFor(
          {required int reciterId, required int surahNumber}) async =>
      'https://example.test/$reciterId/$surahNumber.mp3';
}

final RegExp _latin = RegExp(r'[A-Za-z]');

void main() {
  late JustAudioOrderingHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = JustAudioOrderingHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(_FixedTilawa());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 7, name: "Mishari Rashid al-'Afasy");
    pageManager.init();
    if (getIt.isRegistered<DownloadManager>()) {
      getIt.unregister<DownloadManager>();
    }
    final manager = DownloadManager(source: _SilentSource(), isSupported: true);
    getIt.registerSingleton<DownloadManager>(manager);
    addTearDown(manager.dispose);
  });

  testWidgets('إشعار المشغّل: مفيش ولا حرف لاتيني في العنوان أو القارئ',
      (tester) async {
    // نفس الصورة اللي بعتها أحمد: سورة النساء، والقارئ مشاري راشد العفاسي.
    final surah = Surah(id: 4, title: 'An-Nisa', arabicTitle: 'النساء');
    await pageManager.playSurah(surah);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final items = <MediaItem>[
      ...handler.queue.value,
      if (handler.mediaItem.value != null) handler.mediaItem.value!,
    ];
    expect(items, isNotEmpty, reason: 'المشغّل ما استلمش أي عنصر');

    for (final MediaItem item in items) {
      for (final MapEntry<String, String?> f in <String, String?>{
        'title': item.title,
        'artist': item.artist,
        'album': item.album,
      }.entries) {
        final value = f.value ?? '';
        expect(_latin.hasMatch(value), isFalse,
            reason: '«${f.key}» فيه لاتيني: «$value» (id=${item.id})');
      }
    }
    // والعنوان عربي فعلاً مش فاضي.
    final title = items.first.title;
    expect(title.contains('النساء') || title.contains('نساء'), isTrue,
        reason: 'العنوان مش عربي: «$title»');
  });
}

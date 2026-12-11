// R6 (١١ ديسمبر ٢٠٢٦): بعد reload كان المشغّل بيرجع على أول عنصر في القائمة
// والتظليل على الصف الأول، في الاتجاهين — مهما كانت السورة اللي كانت شغالة.
// السبب: _initLastSession كانت بتشتغل قبل ما الطابور يترجع.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/last_session.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _OkTilawa implements TilawaSource {
  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) async =>
      'https://example.invalid/$reciterId/$surahNumber.mp3';
}

Future<PageManager> _boot(FakeAudioHandler handler) async {
  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(handler);
  if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
  getIt.registerSingleton<TilawaSource>(_OkTilawa());
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  final pageManager = PageManager();
  getIt.registerSingleton<PageManager>(pageManager);
  return pageManager;
}

void main() {
  for (final entry in <(int, List<int>)>[
    (2, [1, 2]), // القائمة: الفاتحة ثم البقرة، والشغالة البقرة (فهرس ١)
    (1, [2, 1]), // القائمة: البقرة ثم الفاتحة، والشغالة الفاتحة (فهرس ١)
  ]) {
    test('استرجاع القائمة بيقف على فهرس السورة المحفوظة (${entry.$1})',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final handler = FakeAudioHandler();
      final pageManager = await _boot(handler);

      // نجهّز التخزين زي ما يكون اتقفل على السورة دي.
      final store = LastSessionStore();
      await store.savePlaylist(entry.$2);
      await store.save(LastSession(
        surahId: entry.$1,
        surahTitle: 'x',
        arabicTitle: 'س',
        positionMs: 5000,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      ));

      pageManager.init();
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        if (handler.commands.any((c) => c.startsWith('skipToQueueItem'))) break;
      }

      final expectedIndex = entry.$2.indexOf(entry.$1);
      expect(handler.commands, contains('skipToQueueItem:$expectedIndex'),
          reason: 'لازم يقف على فهرس $expectedIndex مش صفر');
    });
  }
}

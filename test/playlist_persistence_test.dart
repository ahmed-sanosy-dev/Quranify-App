// R6 (١١ ديسمبر ٢٠٢٦): قائمة التشغيل كانت بتضيع بعد إعادة فتح التطبيق:
// السورة والقارئ والموضع بيتحفظوا، والقائمة لأ.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/last_session.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  test('ترتيب القائمة بيتحفظ بعد أي تغيير', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());

    handler.queue.add(<MediaItem>[
      MediaItem(id: '001', title: 'الفاتحة', extras: <String, dynamic>{'url': 'a'}),
      MediaItem(id: '002', title: 'البقرة', extras: <String, dynamic>{'url': 'b'}),
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 80));

    final saved = await LastSessionStore().loadPlaylist();
    expect(saved, <int>[1, 2], reason: 'الترتيب لازم يتحفظ زي ما هو');
  });
}

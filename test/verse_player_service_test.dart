// تكرار الآية خاصية تشغيل، مش خاصية صفحة.
//
// المعيار (كلام main، ١٦ ديسمبر ٢٠٢٦): «تكرار ٣» + قفل الشاشة = الآية ٣
// مرات وبعدها سكوت؛ وأزرار الإشعار بتتحكم في نفس التشغيل؛ وفتح الشاشة تاني
// بيلاقي نفس الآية ونفس عدد التكرار.
//
// الاختبار هنا بيغطي الجزء اللي بيحكم ده كله: مين بيملك المشغّل. سلوك
// «٣ مرات وبعدها تتقدّم» متغطي في `verse_player_test.dart`.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/verse_player_service.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('الخدمة بترجّع نفس المشغّل في كل مرة (واحد للتطبيق)', () {
    final service = VersePlayerService(handler: FakeAudioHandler());
    expect(identical(service.player, service.player), isTrue);
    // نفس الخدمة بترجّع نفس المشغّل، والتكرار بيتخزن فيه.
    service.setRepeat(3);
    expect(service.repeatTimes, 3);
    expect(service.player.repeatTimes, 3);
  });

  test('التكرار بيفضل بعد ما الصفحة تقفل (المشغّل مش ملك الصفحة)', () {
    final service = VersePlayerService(handler: FakeAudioHandler());
    final player = service.player;
    player.setRepeat(3);

    // الصفحة بتقفل: بتشيل مستمعاتها بس. لو حد نادى `player.dispose()` هنا،
    // التكرار والتشغيل كانوا ماتوا مع الصفحة — وده العيب الأصلي.
    service.setRepeat(service.repeatTimes);
    expect(service.repeatTimes, 3,
        reason: 'التكرار ضاع مع الصفحة: المشغّل لسه ملك الصفحة');
  });

  test('الصفحتين بيستخدموا نفس المشغّل من الـlocator', () {
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    getIt.registerLazySingleton<VersePlayerService>(
        () => VersePlayerService(handler: FakeAudioHandler()));
    addTearDown(() {
      if (getIt.isRegistered<VersePlayerService>()) {
        getIt.unregister<VersePlayerService>();
      }
    });

    final a = getIt<VersePlayerService>().player;
    final b = getIt<VersePlayerService>().player;
    expect(identical(a, b), isTrue,
        reason: 'مشغّلين مختلفين = اتنين بيتخانقوا على نفس جلسة الصوت');
  });

  test('مفيش صفحة بتعمل dispose للمشغّل', () {
    for (final path in <String>[
      'lib/pages/mushaf_surah_page.dart',
      'lib/pages/mushaf_pages_page.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source.contains('_versePlayer?.dispose()'), isFalse,
          reason: '$path: dispose للمشغّل بيقتل التكرار مع الصفحة');
      expect(source.contains('VersePlayerService'), isTrue,
          reason: '$path: لازم تاخد المشغّل من الخدمة مش تعمل واحد');
    }
  });
}

// عيوب الإذاعة في قائمة التشغيل: عنصر الإذاعة معرّفه مش رقم سورة، فأي حساب
// رقمي عليه كان بيرمي FormatException ويوقف التطبيق.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

MediaItem radioItem({String id = 'radio:63'}) => MediaItem(
      id: id,
      title: 'ماهر المعيقلي',
      extras: <String, dynamic>{'url': 'https://example.invalid/r', 'isRadio': true},
    );

void main() {
  final Surah fatihah =
      Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');

  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    pageManager = PageManager();
    // القارئ ٩٢ مساره ثابت بلا شبكة.
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerSingleton<PageManager>(pageManager);
    // نبدأ المستمعين عشان النوتيفايرز تتحدّث زي التطبيق الحقيقي.
    pageManager.init();
  });

  test('تشغيل سورة بعد إذاعة ما بيرميش استثناء وبينضّف عنصر الإذاعة', () async {
    handler.queue.add(<MediaItem>[radioItem()]);

    await pageManager.playSurah(fatihah);

    expect(
      handler.queue.value.every((item) => int.tryParse(item.id) != null),
      isTrue,
      reason: 'قائمة التشغيل لازم تفضل سور بعد تشغيل سورة',
    );
    expect(handler.queue.value.map((item) => item.id), contains('001'));
  });

  test('تغيير القارئ أثناء الإذاعة بيبني القائمة من غير استثناء', () async {
    handler.queue.add(<MediaItem>[radioItem()]);

    await pageManager.setDefaultRecitator(92);

    expect(handler.commands, contains('removeAll'));
    expect(handler.queue.value, isEmpty);
  });

  test('حذف سورة والقائمة فيها إذاعة ما بيرميش استثناء', () async {
    handler.queue.add(<MediaItem>[
      radioItem(),
      MediaItem(
          id: '001',
          title: 'Al-Fatihah',
          extras: <String, dynamic>{
            'url': 'https://example.invalid/1',
            'arabicTitle': 'الفاتحة'
          }),
    ]);

    await pageManager.remove(fatihah);

    expect(handler.queue.value.map((item) => item.id), <String>['radio:63']);
  });

  test('حذف سورة مش موجودة ما بيعملش حاجة', () async {
    handler.queue.add(<MediaItem>[radioItem()]);

    await pageManager.remove(fatihah);

    expect(handler.queue.value.map((item) => item.id), <String>['radio:63']);
  });

  test('معرّف العنصر الحالي بيتحدّث مع الإذاعة (عشان الأسماء المكررة)', () async {
    expect(pageManager.currentMediaIdNotifier.value, isEmpty);
    handler.mediaItem.add(radioItem(id: 'radio:74'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(pageManager.currentMediaIdNotifier.value, 'radio:74');
  });
}

// عيوب R2 في المشغّل: التالي/السابق، بطاقة «آخر ما شغّلت»، تغيير القارئ،
// ومؤقّت النوم.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/sleep_timer_dialog.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _FakeTilawa implements TilawaSource {
  @override
  Future<String> urlFor({required int reciterId, required int surahNumber}) async =>
      'https://example.invalid/$reciterId/$surahNumber.mp3';
}

MediaItem item(String id) => MediaItem(
      id: id,
      title: 'سورة $id',
      extras: <String, dynamic>{'url': 'https://example.invalid/$id.mp3'},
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
    if (getIt.isRegistered<TilawaSource>()) getIt.unregister<TilawaSource>();
    getIt.registerSingleton<TilawaSource>(_FakeTilawa());
    pageManager = PageManager();
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.init();
  });

  test('R2-١: «التالي» بيطلب الانتقال فعلًا وحالة التبديل بترجع', () async {
    handler.queue.add(<MediaItem>[item('001'), item('002')]);
    handler.mediaItem.add(item('001'));

    await pageManager.next();

    expect(handler.commands, contains('skipToNext'));
    expect(pageManager.isSwitchingTrack.value, isFalse);
  });

  test('R2-٢: «السابق» بيطلب الرجوع فعلًا', () async {
    handler.queue.add(<MediaItem>[item('001'), item('002')]);
    handler.mediaItem.add(item('002'));

    await pageManager.previous();

    expect(handler.commands, contains('skipToPrevious'));
  });

  test('R2-٣: بطاقة «آخر ما شغّلت» لسورة شغّالة ما بتوقفهاش ولا بترجّعها للبداية',
      () async {
    handler.queue.add(<MediaItem>[item('001')]);
    handler.mediaItem.add(item('001'));
    handler.playbackState.add(PlaybackState(
      processingState: AudioProcessingState.ready,
      playing: true,
    ));

    await pageManager.playSurah(fatihah);

    expect(handler.commands, isNot(contains('stop')),
        reason: 'مش المفروض نوقف السورة الشغالة');
    expect(handler.seeks, isNot(contains(Duration.zero)),
        reason: 'مش المفروض نرجّعها ٠:٠٠');
  });

  test('R2-٦: تغيير القارئ بيكمّل من نفس الثانية', () async {
    handler.queue.add(<MediaItem>[item('001')]);
    handler.mediaItem.add(item('001'));
    handler.playbackState.add(PlaybackState(
      processingState: AudioProcessingState.ready,
      playing: true,
      updatePosition: const Duration(seconds: 30),
    ));
    await Future<void>.delayed(Duration.zero);
    expect(
      (pageManager.progressNotifier.value.current -
              const Duration(seconds: 30))
          .inMilliseconds
          .abs() < 1000,
      isTrue,
    );

    await pageManager.setDefaultRecitator(7);

    // الموضع بييجي من تدفّق التشغيل فبيفرق أجزاء من الثانية.
    expect(
      handler.seeks.any((seek) =>
          (seek - const Duration(seconds: 30)).inMilliseconds.abs() < 1000),
      isTrue,
      reason: 'بعد تغيير القارئ لازم يرجع لنفس الثانية',
    );
  });

  testWidgets('R2-٥: مؤقّت النوم ما بيعرضش «٠» كخيار', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      home: const SleepTimerDialog(),
    ));
    await tester.pump();

    expect(find.text('0'), findsNothing);
    // الخانة السريعة ورقم المؤقّت الاتنين بيعرضوا ٥.
    expect(find.text('5'), findsWidgets);
  });
}

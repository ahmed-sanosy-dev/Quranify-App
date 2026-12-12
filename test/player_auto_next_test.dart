// متابعة السورة اللي بعدها + عدم رجوع الشريط لورا.
// سبب الفحص (١٠ ديسمبر ٢٠٢٦، أحمد): «المتابعة للسورة اللي بعدها مش بيشتغل»،
// و«المشغل بيتجمد». الاتنين كانوا في منطق `PageManager`: عند نهاية السورة كان
// بيعمل seek(0) + pause، وموضع الوقوف المحفوظ كان بيتطبّق مع كل بثّ للعنصر.
import 'dart:convert';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// نسخة تسجّل التشغيل والوقفة والانتقال، عشان نتأكد من سلوك النهاية.
class _RecordingHandler extends FakeAudioHandler {
  final List<String> calls = <String>[];

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> skipToNext() async => calls.add('next');

  @override
  Future<void> skipToPrevious() async => calls.add('previous');

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async =>
      calls.add('repeat:${repeatMode.name}');
}

String _lastSessionJson(int surahId) => jsonEncode(<String, Object>{
      'surahId': surahId,
      'surahTitle': 'Al-Fatihah',
      'arabicTitle': 'الفاتحة',
      'positionMs': 60000,
      'updatedAtMs': 0,
    });

void main() {
  final Surah fatihah =
      Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');

  late _RecordingHandler handler;
  late PageManager pageManager;

  Future<void> boot(
      {Map<String, Object> prefs = const <String, Object>{}}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'recitator': 92,
      ...prefs,
    });
    handler = _RecordingHandler();
    if (getIt.isRegistered<AudioHandler>()) {
      getIt.unregister<AudioHandler>();
    }
    getIt.registerSingleton<AudioHandler>(handler);
    pageManager = PageManager();
    if (getIt.isRegistered<PageManager>()) {
      getIt.unregister<PageManager>();
    }
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value =
        Recitator(id: 92, name: 'ياسر الدوسري');
    pageManager.init();
    await pumpEventQueue();
  }

  void finishCurrentSurah() {
    handler.playbackState.add(PlaybackState(
      processingState: AudioProcessingState.completed,
      playing: true,
    ));
  }

  test('نهاية السورة تكمّل على السورة اللي بعدها', () async {
    await boot();
    await pageManager.add(fatihah);
    handler.mediaItem.add(handler.queue.value.first);
    await pumpEventQueue();
    handler.calls.clear();

    finishCurrentSurah();
    await pumpEventQueue();

    expect(handler.queue.value.map((item) => item.id).toList(),
        <String>['001', '002']);
    expect(handler.calls, contains('play'));
    expect(handler.calls, contains('next'));
  });

  test('لو المتابعة مقفولة: وقفة عند الآخر بلا سورة جديدة', () async {
    await boot();
    pageManager.setAutoNext(false);
    await pageManager.add(fatihah);
    handler.mediaItem.add(handler.queue.value.first);
    await pumpEventQueue();
    handler.calls.clear();

    finishCurrentSurah();
    await pumpEventQueue();

    expect(
        handler.queue.value.map((item) => item.id).toList(), <String>['001']);
    expect(handler.calls, contains('pause'));
    expect(handler.calls, isNot(contains('next')));
  });

  test('وضع تكرار السورة يعيدها من الأول ولا ينتقل للتالية', () async {
    await boot();
    await pageManager.add(fatihah);
    handler.mediaItem.add(handler.queue.value.first);
    await pumpEventQueue();
    pageManager.repeat(); // none -> all
    pageManager.repeat(); // all -> one
    handler.calls.clear();
    handler.seeks.clear();

    finishCurrentSurah();
    await pumpEventQueue();

    expect(
        handler.queue.value.map((item) => item.id).toList(), <String>['001']);
    expect(handler.seeks, contains(Duration.zero));
    expect(handler.calls, contains('play'));
  });

  test('آخر سورة في المصحف تقف بلا انتقال', () async {
    await boot();
    final Surah nas = Surah(id: 114, title: 'An-Nas', arabicTitle: 'الناس');
    await pageManager.add(nas);
    handler.mediaItem.add(handler.queue.value.first);
    await pumpEventQueue();
    handler.calls.clear();

    finishCurrentSurah();
    await pumpEventQueue();

    expect(
        handler.queue.value.map((item) => item.id).toList(), <String>['114']);
    expect(handler.calls, contains('pause'));
    expect(handler.calls, isNot(contains('next')));
  });

  // التنقل بين السور يبدأ من ٠٠:٠٠ (أحمد، ١٢ ديسمبر ٢٠٢٦): «المفروض لما
  // ينتقل بين السور ميجيبش من آخر نقطة كانت شغالة». الاستئناف للسورة اللي
  // كانت شغالة بس.
  test('سورة تانية ليها موضع محفوظ بتفتح من ٠٠:٠٠', () async {
    await boot(prefs: <String, Object>{
      'position_2': 90000,
      'lastSession': _lastSessionJson(1),
    });
    await pageManager
        .add(Surah(id: 2, title: 'Al-Baqarah', arabicTitle: 'البقرة'));
    final item = handler.queue.value.first;
    handler.mediaItem.add(item);
    await pumpEventQueue();

    expect(handler.seeks, isEmpty,
        reason: 'الانتقال لسورة تانية يبدأ من الأول مش من نقطة قديمة');
  });

  // «التالي» في الإشعار لما السورة مش في الطابور (أحمد، ١٢ ديسمبر ٢٠٢٦):
  // الطابور بيبقى فيه سورة واحدة، فالمشغّل بياخد السورة اللي بعدها من الكتالوج
  // وبيشغّلها من نفس مسار اختيار السورة.
  test('«التالي» من الكتالوج بيشغّل السورة اللي بعدها', () async {
    await boot();

    expect(await pageManager.playSurahById(2), isTrue);
    await pumpEventQueue();

    expect(handler.queue.value.length, 1);
    expect(handler.queue.value.first.id, '002');
    expect(handler.calls, contains('play'));
  });

  test('سورة مش في الكتالوج ما بتشتغلش', () async {
    await boot();

    expect(await pageManager.playSurahById(999), isFalse);
    expect(handler.queue.value, isEmpty);
  });

  test('الموضع المحفوظ يتطبّق مرة واحدة للسورة اللي كانت شغالة', () async {
    await boot(prefs: <String, Object>{
      'position_1': 60000,
      'lastSession': _lastSessionJson(1),
    });
    await pageManager.add(fatihah);
    final item = handler.queue.value.first;
    handler.mediaItem.add(item);
    await pumpEventQueue();

    expect(handler.seeks, contains(const Duration(minutes: 1)));

    // تحديث المدة بثّ جديد لنفس العنصر: ما يرجعش الشريط لورا.
    handler.seeks.clear();
    handler.mediaItem.add(item.copyWith(duration: const Duration(minutes: 7)));
    await pumpEventQueue();
    expect(handler.seeks, isEmpty);
  });
}

// وضع كلمة-كلمة في مشغّل الآيات: كل كلمة عنصر لوحده في الطابور، والتعليم
// بيتحرّك مع الكلمة اللي صوتها شغّال. قبل كده المشغّل كان بيعرف الآية بس.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/word_audio.dart';
import 'package:quran_fi/services/word_timings.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioHandler handler;
  late Map<int, List<VerseWordAudio>> wordsByAyah;
  late Map<int, List<VerseWordTiming>> timingsByAyah;

  Future<Uri?> resolver(int surah, int ayah) async =>
      Uri.parse('https://example.test/$surah$ayah.mp3');

  Future<List<VerseWordAudio>> resolveWords(int surah, int ayah) async =>
      wordsByAyah[ayah] ?? const <VerseWordAudio>[];

  List<VerseWordAudio> words(int ayah, int count) =>
      List<VerseWordAudio>.generate(
        count,
        (i) => VerseWordAudio(
          position: i + 1,
          text: 'كلمة${i + 1}',
          uri: Uri.parse('https://example.test/w$ayah${i + 1}.mp3'),
        ),
      );

  Future<List<VerseWordTiming>> resolveTimings(int surah, int ayah) async =>
      timingsByAyah[ayah] ?? const <VerseWordTiming>[];

  setUp(() {
    handler = FakeAudioHandler();
    wordsByAyah = <int, List<VerseWordAudio>>{2: words(2, 3), 3: words(3, 2)};
    timingsByAyah = <int, List<VerseWordTiming>>{};
  });

  test('معرّف عنصر الكلمة بيتقرا ويرجع سورة وآية وكلمة', () {
    expect(VersePlayer.wordItemId(2, 255, 7), 'word:2:255:7');
    expect(VersePlayer.parseWordItemId('word:2:255:7'),
        (surah: 2, ayah: 255, word: 7));
    expect(VersePlayer.parseWordItemId('verse:2:255'), isNull);
    expect(VersePlayer.parseWordItemId('word:2:255'), isNull);
  });

  test('الوضع بيحط كل كلمات الآية في الطابور وبيعلّم أول كلمة', () async {
    final player = VersePlayer(
      handler: handler,
      resolveUrl: resolver,
      resolveWords: resolveWords,
    )..wordByWord = true;

    final ok = await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

    expect(ok, isTrue);
    expect(handler.queue.value.map((item) => item.id),
        <String>['word:2:2:1', 'word:2:2:2', 'word:2:2:3']);
    expect(handler.queue.value.first.extras?['url'],
        'https://example.test/w21.mp3');
    expect(player.currentAyah.value, 2);
    expect(player.currentWord.value, 1);
  });

  test('لما المشغّل ينتقل لكلمة تانية العلَم بيتحرّك', () async {
    final player = VersePlayer(
      handler: handler,
      resolveUrl: resolver,
      resolveWords: resolveWords,
    )..wordByWord = true;
    await player.playFrom(surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

    handler.mediaItem.add(handler.queue.value[2]);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(player.currentWord.value, 3);
    expect(player.currentAyah.value, 2);
  });

  test('نهاية كلمات الآية بتودّي للآية اللي بعدها بكلماتها', () async {
    final player = VersePlayer(
      handler: handler,
      resolveUrl: resolver,
      resolveWords: resolveWords,
    )..wordByWord = true;
    await player.playFrom(surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

    handler.playbackState
        .add(PlaybackState(processingState: AudioProcessingState.completed));
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(player.currentAyah.value, 3);
    expect(handler.queue.value.map((item) => item.id),
        <String>['word:2:3:1', 'word:2:3:2']);
  });

  test('لو مفيش كلمات للآية بيرجع لصوت الآية كاملة', () async {
    wordsByAyah = <int, List<VerseWordAudio>>{};
    final player = VersePlayer(
      handler: handler,
      resolveUrl: resolver,
      resolveWords: resolveWords,
    )..wordByWord = true;

    final ok = await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

    expect(ok, isTrue);
    expect(handler.queue.value.single.id, 'verse:2:2');
    expect(player.currentWord.value, isNull);
    expect(player.currentAyah.value, 2);
  });

  test('الوضع المقفول بيفضل يشغّل الآية كاملة', () async {
    final player = VersePlayer(
      handler: handler,
      resolveUrl: resolver,
      resolveWords: resolveWords,
    );
    await player.playFrom(surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

    expect(handler.queue.value.single.id, 'verse:2:2');
    expect(player.currentWord.value, isNull);
  });

  group('بالقارئ المختار لما الخادم عنده توقيتات كلمات', () {
    setUp(() {
      timingsByAyah = <int, List<VerseWordTiming>>{
        2: const <VerseWordTiming>[
          VerseWordTiming(word: 1, startMs: 0, endMs: 500),
          VerseWordTiming(word: 2, startMs: 500, endMs: 1200),
          VerseWordTiming(word: 3, startMs: 1200, endMs: 2000),
        ],
        3: const <VerseWordTiming>[
          VerseWordTiming(word: 1, startMs: 0, endMs: 900),
          VerseWordTiming(word: 2, startMs: 900, endMs: 1800),
        ],
      };
    });

    test('صوت الآية زي ما هو، والتعليم بيتحرّك مع الموضع', () async {
      final player = VersePlayer(
        handler: handler,
        resolveUrl: resolver,
        resolveWords: resolveWords,
        resolveTimings: resolveTimings,
      )..wordByWord = true;

      await player.playFrom(
          surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

      // صوت الآية للقارئ المختار، مش ملفات الكلمة-كلمة الثابتة.
      expect(handler.queue.value.single.id, 'verse:2:2');
      expect(player.usedFixedWordAudio, isFalse);
      expect(player.currentWord.value, 1);

      handler.playbackState.add(PlaybackState(
        playing: true,
        processingState: AudioProcessingState.ready,
        updatePosition: const Duration(milliseconds: 700),
        updateTime: DateTime.now(),
        speed: 1.0,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(player.currentWord.value, 2);

      handler.playbackState.add(PlaybackState(
        playing: true,
        processingState: AudioProcessingState.ready,
        updatePosition: const Duration(milliseconds: 1500),
        updateTime: DateTime.now(),
        speed: 1.0,
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(player.currentWord.value, 3);
      expect(player.currentAyah.value, 2);

      await player.dispose();
    });

    test('آخر آية في النطاق: بيقف عندها مش بيكمّل', () async {
      final player = VersePlayer(
        handler: handler,
        resolveUrl: resolver,
        resolveWords: resolveWords,
        resolveTimings: resolveTimings,
      )..wordByWord = true;
      await player.playFrom(
          surah: 2, ayah: 3, lastAyah: 3, surahName: 'البقرة');

      handler.playbackState
          .add(PlaybackState(processingState: AudioProcessingState.completed));
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(player.currentAyah.value, 3);
      expect(handler.commands, contains('pause'));
      await player.dispose();
    });

    test('الآية اللي بعدها بتاخد توقيتاتها هي كمان', () async {
      final player = VersePlayer(
        handler: handler,
        resolveUrl: resolver,
        resolveWords: resolveWords,
        resolveTimings: resolveTimings,
      )..wordByWord = true;
      await player.playFrom(
          surah: 2, ayah: 2, lastAyah: 3, surahName: 'البقرة');

      handler.playbackState
          .add(PlaybackState(processingState: AudioProcessingState.completed));
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(player.currentAyah.value, 3);
      expect(handler.queue.value.single.id, 'verse:2:3');
      expect(player.currentWord.value, 1);
      await player.dispose();
    });
  });
}

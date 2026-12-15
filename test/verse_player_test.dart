// تشغيل الآية آية-آية: عناصر بطابور المشغّل نفسه، والتقدّم عند نهاية كل آية.
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/verse_player.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeAudioHandler handler;
  late List<String> resolved;

  Future<Uri?> resolver(int surah, int ayah) async {
    resolved.add('$surah:$ayah');
    if (ayah == 9) return null; // آية مش متاحة للاختبار
    return Uri.parse('https://example.test/$surah$ayah.mp3');
  }

  setUp(() {
    handler = FakeAudioHandler();
    resolved = <String>[];
  });

  test('معرّف العنصر بيتقرا ويرجع سورة وآية', () {
    expect(VersePlayer.itemId(2, 255), 'verse:2:255');
    expect(VersePlayer.parseItemId('verse:2:255'),
        (surah: 2, ayah: 255));
    expect(VersePlayer.parseItemId('7'), isNull);
    expect(VersePlayer.parseItemId('verse:2'), isNull);
  });

  test('التشغيل من آية بيحط عنصر الآية في الطابور ويشغّل', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);

    final ok = await player.playFrom(
      surah: 2,
      ayah: 2,
      lastAyah: 4,
      surahName: 'البقرة',
    );

    expect(ok, isTrue);
    expect(handler.queue.value, hasLength(1));
    expect(handler.queue.value.single.id, 'verse:2:2');
    expect(handler.queue.value.single.extras?['url'],
        'https://example.test/22.mp3');
    expect(player.currentAyah.value, 2);
    expect(handler.commands, contains('play'));
  });

  test('نهاية الآية بتقدّم للآية اللي بعدها وتحدّث العلَم', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);
    await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 4, surahName: 'البقرة');

    handler.playbackState.add(
        PlaybackState(processingState: AudioProcessingState.completed));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(player.currentAyah.value, 3);
    expect(handler.queue.value.single.id, 'verse:2:3');
    expect(resolved, contains('2:3'));
  });

  test('آخر آية في النطاق: وقفة بدل ما يكمّل', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);
    await player.playFrom(
        surah: 2, ayah: 4, lastAyah: 4, surahName: 'البقرة');

    handler.playbackState.add(
        PlaybackState(processingState: AudioProcessingState.completed));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(player.currentAyah.value, 4, reason: 'ما زادش لآية بره النطاق');
    expect(handler.commands, contains('pause'));
  });

  test('آية مش متاحة: بيرجع false ويفضّي الحالة', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);

    final ok = await player.playFrom(
        surah: 2, ayah: 9, lastAyah: 10, surahName: 'البقرة');

    expect(ok, isFalse);
    expect(player.currentAyah.value, isNull);
  });

  test('stop بيفضّي الطابور ويرجّع العلَم لـnull', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);
    await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 4, surahName: 'البقرة');

    await player.stop();

    expect(player.currentAyah.value, isNull);
    expect(handler.queue.value, isEmpty);
  });

  test('تكرار الآية ٣ مرات: بتعيد نفس الآية مرتين قبل ما تتقدّم', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);
    await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 4, surahName: 'البقرة');
    player.setRepeat(3);

    Future<void> finishOne() async {
      handler.playbackState.add(
          PlaybackState(processingState: AudioProcessingState.completed));
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }

    await finishOne();
    expect(player.currentAyah.value, 2, reason: 'التكرار الأول لسه على نفس الآية');
    await finishOne();
    expect(player.currentAyah.value, 2, reason: 'التكرار التاني برضه');
    await finishOne();
    expect(player.currentAyah.value, 3, reason: 'بعد ٣ مرات نتقدّم للآية اللي بعدها');
    expect(handler.commands.where((c) => c == 'play').length, greaterThan(1));
  });

  test('تكرار بلا نهاية: ما بيتقدّمش أبدًا', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);
    await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 4, surahName: 'البقرة');
    player.setRepeat(-1);

    for (var i = 0; i < 4; i++) {
      handler.playbackState.add(
          PlaybackState(processingState: AudioProcessingState.completed));
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }

    expect(player.currentAyah.value, 2);
    expect(handler.seeks, isNotEmpty, reason: 'بيرجع لأول الآية بدل ما يتقدّم');
  });

  test('إلغاء التكرار بيرجّع التقدّم الطبيعي', () async {
    final player = VersePlayer(handler: handler, resolveUrl: resolver);
    await player.playFrom(
        surah: 2, ayah: 2, lastAyah: 4, surahName: 'البقرة');
    player.setRepeat(5);
    player.setRepeat(0);

    handler.playbackState.add(
        PlaybackState(processingState: AudioProcessingState.completed));
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(player.currentAyah.value, 3);
  });
}

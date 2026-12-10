// عيب «تجمد المشغل» (١٠ ديسمبر ٢٠٢٦): التطبيق ما ينتظرش خدمة الصوت قبل أول إطار،
// والنداءات اللي بتحصل قبل ما تجهز تتنفّذ عليها أول ما تجهز.
import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/deferred_audio_handler.dart';

import 'helpers/fake_audio_handler.dart';

/// يسجّل نداءات التشغيل/الإيقاف كمان، لأن البديل الأساسي بيسجّل customAction بس.
class _RecordingHandler extends FakeAudioHandler {
  final List<String> calls = <String>[];

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async =>
      calls.add('setShuffleMode');
}

void main() {
  test('نداء التشغيل قبل التهيئة ينتظر ويُنفَّذ على المعالج الحقيقي', () async {
    final deferred = DeferredAudioHandler();
    final real = _RecordingHandler();
    final gate = Completer<AudioHandler>();
    var starts = 0;
    deferred.ensureReady = () {
      starts++;
      return gate.future;
    };

    // المستخدم داس تشغيل قبل ما الخدمة تجهز: مفيش تعليق، النداء بيتحفظ.
    final playing = deferred.play();
    expect(deferred.isReady, isFalse);
    expect(deferred.pendingCount, 1);

    gate.complete(real);
    await playing;
    await Future<void>.delayed(Duration.zero);

    expect(deferred.isReady, isTrue);
    expect(deferred.pendingCount, 0);
    expect(real.calls, contains('play'));
    expect(starts, 1);
  });

  test('أوامر كتير قبل التهيئة تبدأ محاولة واحدة فقط', () async {
    final deferred = DeferredAudioHandler();
    final real = _RecordingHandler();
    var starts = 0;
    deferred.ensureReady = () async {
      starts++;
      return real;
    };

    await Future.wait<void>([
      deferred.play(),
      deferred.pause(),
      deferred.setShuffleMode(AudioServiceShuffleMode.all),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(starts, 1);
    expect(real.calls, containsAll(<String>['play', 'pause', 'setShuffleMode']));
  });

  test('customAction قبل التهيئة يرجع نتيجة بعد ما تجهز', () async {
    final deferred = DeferredAudioHandler();
    final real = FakeAudioHandler();
    deferred.ensureReady = () async => real;

    await deferred.customAction('setSoundIndex', <String, dynamic>{'index': 2});
    expect(real.commands, contains('setSoundIndex'));
  });

  test('لو التهيئة فشلت، الخطأ يتسجل والتطبيق يفضل شغال', () async {
    final deferred = DeferredAudioHandler();
    deferred.ensureReady = () async => throw StateError('service dead');

    await deferred.play();
    expect(deferred.isReady, isFalse);
    expect(deferred.initError.value, isA<StateError>());
  });

  test('حالة التشغيل من المعالج الحقيقي توصل للمعالج المؤقت', () async {
    final deferred = DeferredAudioHandler();
    final real = FakeAudioHandler();
    deferred.attach(real);

    real.playbackState.add(PlaybackState(playing: true));
    await Future<void>.delayed(Duration.zero);
    expect(deferred.playbackState.value.playing, isTrue);
  });
}

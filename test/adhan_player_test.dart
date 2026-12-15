// مشغّل الأذان: تشغيل، كتم (صوت صفر والتشغيل شغال)، إيقاف، وأوامر الإشعار.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_player.dart';
import 'package:quran_fi/services/notifications/adhan_action_handler.dart';
import 'package:quran_fi/services/notifications/adhan_commands.dart';

class _FakeEngine implements AdhanAudioEngine {
  final List<String> calls = <String>[];
  final StreamController<bool> completion = StreamController<bool>.broadcast();

  @override
  Stream<bool> get completed => completion.stream;
  double volume = 1;
  bool _playing = false;

  @override
  Future<Duration?> load(String rawResource) async {
    calls.add('load:$rawResource');
    return const Duration(minutes: 3);
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _playing = true;
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing = false;
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    _playing = false;
  }

  @override
  Future<void> setVolume(double value) async {
    calls.add('volume:$value');
    volume = value;
  }

  @override
  Duration get position => const Duration(seconds: 42);

  @override
  Duration? get duration => const Duration(minutes: 3);

  @override
  bool get playing => _playing;
}

void main() {
  test('التشغيل بيحمّل الصوت المختار ويشغّله بصوت كامل', () async {
    final engine = _FakeEngine();
    final player = AdhanPlayer(engine: engine);
    addTearDown(player.dispose);

    await player.start('adhan_makkah');

    expect(engine.calls, <String>[
      'load:adhan_makkah',
      'volume:1.0',
      'play',
    ]);
    expect(player.isPlaying, isTrue);
    expect(player.duration, const Duration(minutes: 3));
    expect(player.position, const Duration(seconds: 42));
  });

  test('الكتم بيوطّي الصوت لصفر والتشغيل شغال', () async {
    final engine = _FakeEngine();
    final player = AdhanPlayer(engine: engine);
    addTearDown(player.dispose);
    await player.start('adhan_makkah');

    await player.mute();

    expect(engine.volume, 0);
    expect(engine.playing, isTrue, reason: 'الكتم مش إيقاف');
    expect(player.isMuted, isTrue);

    await player.unmute();
    expect(engine.volume, 1);
    expect(player.isMuted, isFalse);
  });

  test('أمر «إيقاف» من الإشعار بيوقف المشغّل', () async {
    final engine = _FakeEngine();
    final player = AdhanPlayer(engine: engine);
    addTearDown(player.dispose);
    await player.start('adhan_makkah');

    adhanActionBackgroundHandlerForTest(kAdhanActionStop);
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(engine.playing, isFalse);
    expect(engine.calls, contains('stop'));
    expect(player.isPlaying, isFalse);
  });

  test('أمر «كتم» من الإشعار بيسيب التشغيل ويوطّي الصوت', () async {
    final engine = _FakeEngine();
    final player = AdhanPlayer(engine: engine);
    addTearDown(player.dispose);
    await player.start('adhan_makkah');

    adhanActionBackgroundHandlerForTest(kAdhanActionMute);
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(engine.volume, 0);
    expect(engine.playing, isTrue);
  });

  test('نهاية الملف: إيقاف + إلغاء الإشعار (مفيش إشعار عالق)', () async {
    final engine = _FakeEngine();
    final player = AdhanPlayer(engine: engine);
    addTearDown(player.dispose);
    var notificationCancelled = 0;
    player.onFinished = () async => notificationCancelled++;
    await player.start('adhan_makkah');

    engine.completion.add(true);
    await Future<void>.delayed(const Duration(milliseconds: 80));

    expect(engine.playing, isFalse);
    expect(notificationCancelled, 1);
    expect(player.isPlaying, isFalse);
  });

  test('بعد الإيقاف البورت مقفول والأمر no-op من غير crash', () async {
    final engine = _FakeEngine();
    final player = AdhanPlayer(engine: engine);
    addTearDown(player.dispose);
    await player.start('adhan_makkah');
    await player.stop();

    expect(() => adhanActionBackgroundHandlerForTest(kAdhanActionStop),
        returnsNormally);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(engine.calls.where((c) => c == 'stop').length, 1);
  });
}

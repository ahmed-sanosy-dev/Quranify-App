import 'dart:async';

import 'package:audio_session/audio_session.dart'
    show AndroidAudioAttributes, AndroidAudioContentType, AndroidAudioUsage;
import 'package:just_audio/just_audio.dart';
import 'package:quran_fi/services/notifications/adhan_commands.dart';

/// محرّك صوت الأذان — واجهة عشان المشغّل يتاختبار ببديل بلا منصة.
abstract class AdhanAudioEngine {
  /// يحمّل ملف الأذان من `res/raw` ويرجّع مدته لو معروفة.
  Future<Duration?> load(String rawResource);

  Future<void> play();
  Future<void> pause();
  Future<void> stop();

  /// مستوى الصوت من ٠ لـ١. «كتم» = صفر مع سيب التشغيل شغال.
  Future<void> setVolume(double volume);

  Duration get position;
  Duration? get duration;
  bool get playing;

  /// بيبعت `true` لما الملف يخلص (مش لما نقف إحنا).
  Stream<bool> get completed;
}

/// تنفيذ حقيقي على `just_audio` بخصائص صوت المنبّه.
///
/// `USAGE_ALARM` مش `USAGE_MEDIA` بقصد: ستريم المنبّه **مش بيتأثر** بوضع
/// الصامت ولا بيوقفه عدم الإزعاج (لو المستخدم سامح بالمنبّهات)، ومستواه
/// مستقل عن فوليوم الوسائط اللي ممكن يبقى صفر. والمحتوى `sonification` عشان
/// النظام يعامله كتنبيه مش كأغنية.
class JustAudioAdhanEngine implements AdhanAudioEngine {
  JustAudioAdhanEngine(
      {AudioPlayer? player, this.packageName = 'com.tarteel.app'})
      : _player = player ?? AudioPlayer();

  final AudioPlayer _player;
  final String packageName;

  @override
  Future<Duration?> load(String rawResource) async {
    await _player.setAndroidAudioAttributes(const AndroidAudioAttributes(
      contentType: AndroidAudioContentType.sonification,
      usage: AndroidAudioUsage.alarm,
    ));
    return _player.setAudioSource(AudioSource.uri(
      Uri.parse('android.resource://$packageName/raw/$rawResource'),
    ));
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Duration get position => _player.position;

  @override
  Duration? get duration => _player.duration;

  @override
  bool get playing => _player.playing;

  @override
  Stream<bool> get completed => _player.processingStateStream
      .map((state) => state == ProcessingState.completed);

  Future<void> dispose() => _player.dispose();
}

/// مشغّل الأذان: تشغيل · إيقاف · كتم، ومستقبِل أوامر أزرار الإشعار.
class AdhanPlayer {
  AdhanPlayer({AdhanAudioEngine? engine, AdhanCommandChannel? channel})
      : _engine = engine ?? JustAudioAdhanEngine(),
        _channel = channel ?? AdhanCommandChannel();

  final AdhanAudioEngine _engine;
  final AdhanCommandChannel _channel;

  String? _resource;
  bool _muted = false;
  StreamSubscription<bool>? _completion;
  Completer<void>? _finished;

  /// بيتنفّذ لما الأذان يخلص لوحده: إيقاف وتحرير الصوت وإلغاء الإشعار.
  Future<void> Function()? onFinished;

  /// بيتحل لما الأذان يخلص أو يتوقف.
  Future<void> get finished => (_finished ??= Completer<void>()).future;

  bool get isPlaying => _engine.playing;
  bool get isMuted => _muted;
  Duration get position => _engine.position;
  Duration? get duration => _engine.duration;
  String? get resource => _resource;

  /// يشغّل أذان الصوت المختار ويسجّل بورت أوامر الإشعار.
  ///
  /// البورت بيتسجّل وقت التشغيل بس، وبيتمسح في `finally` عشان أمر جاي بعد
  /// ما الأذان يخلص يبقى no-op آمن.
  Future<void> start(String rawResource) async {
    _resource = rawResource;
    _muted = false;
    try {
      _channel.start((command) {
        switch (command) {
          case AdhanCommand.stop:
            unawaited(stop());
          case AdhanCommand.mute:
            unawaited(mute());
        }
      });
      await _engine.load(rawResource);
      await _engine.setVolume(1);
      // نهاية الملف: إيقاف وتحرير الصوت وإلغاء الإشعار، مش إشعار عالق.
      _completion?.cancel();
      _completion = _engine.completed.listen((done) {
        if (!done) return;
        unawaited(_finish());
      });
      await _engine.play();
    } catch (error) {
      _channel.stop();
      _resource = null;
      rethrow;
    }
  }

  /// كتم: الصوت صفر والتشغيل شغال.
  Future<void> mute() async {
    if (!_engine.playing) return;
    _muted = true;
    await _engine.setVolume(0);
  }

  Future<void> unmute() async {
    if (!_engine.playing) return;
    _muted = false;
    await _engine.setVolume(1);
  }

  /// نهاية طبيعية للملف: نفس مسار الإيقاف + إلغاء الإشعار.
  Future<void> _finish() async {
    await stop();
    await onFinished?.call();
    if (!(_finished?.isCompleted ?? true)) _finished!.complete();
  }

  /// إيقاف كامل: يوقف الصوت ويقفل بورت الأوامر.
  Future<void> stop() async {
    try {
      await _engine.stop();
    } finally {
      _muted = false;
      _resource = null;
      _channel.stop();
      await _completion?.cancel();
      _completion = null;
      if (!(_finished?.isCompleted ?? true)) _finished!.complete();
    }
  }

  Future<void> dispose() async {
    await stop();
    _channel.stop();
  }
}

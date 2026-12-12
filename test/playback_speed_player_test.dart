// سرعة التلاوة على المشغّل الحقيقي: بتوصل لمشغّل التلاوة وحده، وصوت الطبيعة
// ما بياخدهاش. بنثبّت منصة just_audio وهمية عشان نشوف بالظبط مين اللي استلم
// السرعة، لأن المشغّلين الاتنين بيتولّدوا جوه `MyAudioHandler`.
import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/playback_speed.dart';

class _FakeJustAudio extends JustAudioPlatform {
  final List<String> inits = <String>[];
  final Map<String, List<double>> speeds = <String, List<double>>{};

  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    inits.add(request.id);
    return _FakePlayer(request.id, speeds);
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(
          DisposePlayerRequest request) async =>
      DisposePlayerResponse();

  @override
  Future<DisposeAllPlayersResponse> disposeAllPlayers(
          DisposeAllPlayersRequest request) async =>
      DisposeAllPlayersResponse();
}

class _FakePlayer extends AudioPlayerPlatform {
  _FakePlayer(super.id, this.speeds);

  final Map<String, List<double>> speeds;
  final StreamController<PlaybackEventMessage> _events =
      StreamController<PlaybackEventMessage>.broadcast();

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;

  @override
  Future<LoadResponse> load(LoadRequest request) async {
    // just_audio بيستنى حالة غير loading بعد التحميل، فبنعلن ready.
    _events.add(PlaybackEventMessage(
      processingState: ProcessingStateMessage.ready,
      updateTime: DateTime.now(),
      updatePosition: Duration.zero,
      bufferedPosition: Duration.zero,
      duration: const Duration(seconds: 1),
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null,
    ));
    return LoadResponse(duration: const Duration(seconds: 1));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async => PlayResponse();

  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async =>
      SetVolumeResponse();

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async {
    speeds.putIfAbsent(id, () => <double>[]).add(request.speed);
    return SetSpeedResponse();
  }

  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async =>
      SetPitchResponse();

  @override
  Future<SetSkipSilenceResponse> setSkipSilence(
          SetSkipSilenceRequest request) async =>
      SetSkipSilenceResponse();

  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async =>
      SetLoopModeResponse();

  @override
  Future<SetShuffleModeResponse> setShuffleMode(
          SetShuffleModeRequest request) async =>
      SetShuffleModeResponse();

  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(
          SetShuffleOrderRequest request) async =>
      SetShuffleOrderResponse();

  @override
  Future<SeekResponse> seek(SeekRequest request) async => SeekResponse();

  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(
          SetAndroidAudioAttributesRequest request) async =>
      SetAndroidAudioAttributesResponse();

  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async =>
      DisposeResponse();
}

/// يشغّل مشغّل التلاوة ومشغّل صوت الطبيعة على المنصة الوهمية.
Future<(_FakeJustAudio, MyAudioHandler, String, String)>
    _runningHandler() async {
  final platform = _FakeJustAudio();
  JustAudioPlatform.instance = platform;
  final handler = MyAudioHandler();
  // `_loadEmptyPlaylist` في الباني بيلغي أي تحميل متزامن معه، فبنستناه يخلص.
  await Future<void>.delayed(const Duration(milliseconds: 50));
  handler.queue.add(<MediaItem>[
    MediaItem(
      id: '1',
      title: 'الفاتحة',
      extras: {'url': 'https://example.com/1.mp3'},
    ),
  ]);
  // أول تشغيل بيحمّل المصدر، وبكده مشغّل التلاوة بيتفعّل على المنصة.
  await handler.play();
  // وصوت الطبيعة كمان بيتفعّل، عشان نتأكد إنه موجود وما اتغيّرش.
  await handler.customAction('setSoundIndex', {'index': 1});
  await Future<void>.delayed(const Duration(milliseconds: 50));
  expect(platform.inits.length, 2,
      reason: 'المشغّلين لازم يكونوا على المنصة، وإلا الاختبار ما بيثبتش حاجة');
  return (platform, handler, platform.inits.first, platform.inits.last);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // just_audio بينسخ ملف صوت الطبيعة لمجلد مؤقت قبل التحميل، فبنجاوب على
  // path_provider بمجلد حقيقي بدل ما يرمي MissingPluginException.
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async =>
          Directory.systemTemp.createTempSync('tarteel-speed').path,
    );
  });

  test('السرعة بتوصل لمشغّل التلاوة وحده', () async {
    final (platform, handler, recitationId, soundId) = await _runningHandler();

    await handler.setSpeed(1.5);

    // just_audio بيسجّل سرعة التفعيل (١) أول ما المشغّل يقوم، فالمهم آخر قيمة.
    expect(platform.speeds[recitationId]!.last, 1.5);
    expect(platform.speeds[soundId] ?? <double>[], isNot(contains(1.5)),
        reason: 'صوت الطبيعة مش تلاوة: سرعته ما تتغيّرش مع سرعة التلاوة');
  });

  test('السرعات الأربعة كلها بتوصل زي ما هي', () async {
    final (platform, handler, recitationId, _) = await _runningHandler();

    for (final speed in PlaybackSpeed.values) {
      await handler.setSpeed(speed.value);
    }

    // أول قيمة هي سرعة التفعيل اللي just_audio بيبعتها لوحده؛ الباقي مننا.
    expect(platform.speeds[recitationId]!.sublist(1), <double>[0.75, 1, 1.25, 1.5]);
  });

  test('السرعة بتفضل على السورة اللي بعدها', () async {
    final (platform, handler, recitationId, _) = await _runningHandler();

    await handler.setSpeed(1.5);
    // سورة جديدة: قائمة جديدة، تحميل جديد على نفس المشغّل.
    handler.queue.add(<MediaItem>[
      MediaItem(
        id: '2',
        title: 'البقرة',
        extras: {'url': 'https://example.com/2.mp3'},
      ),
    ]);
    await handler.play();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(platform.speeds[recitationId]!.last, 1.5,
        reason: 'السرعة إعداد للمشغّل مش للسورة، فالسورة الجديدة بتكمل عليها');
  });

  test('سرعة غير صالحة بتتجاهل من غير ما توصل للمشغّل', () async {
    final (platform, handler, recitationId, _) = await _runningHandler();

    await handler.setSpeed(0);
    await handler.setSpeed(-1);
    await handler.setSpeed(double.nan);

    expect(platform.speeds[recitationId], <double>[1],
        reason: 'الوحيدة اللي وصلت هي سرعة التفعيل: القيم الغلط ما اتبعتتش');
    expect(handler.speed, 1, reason: 'السرعة الافتراضية تفضل ١');
  });
}

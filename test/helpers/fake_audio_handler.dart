import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:quran_fi/services/track_duration.dart';
import 'package:rxdart/rxdart.dart';

/// بديل بسيط لمشغّل الصوت: يحفظ قائمة التشغيل في الذاكرة ويسجّل الأوامر.
///
/// يُستخدم لاختبار منطق قائمة التشغيل بدون جهاز ولا شبكة.
class FakeAudioHandler implements AudioHandler, TrackDurationSource {
  @override
  final BehaviorSubject<List<MediaItem>> queue =
      BehaviorSubject<List<MediaItem>>.seeded(<MediaItem>[]);
  @override
  final BehaviorSubject<PlaybackState> playbackState =
      BehaviorSubject<PlaybackState>.seeded(PlaybackState());
  @override
  final BehaviorSubject<MediaItem?> mediaItem =
      BehaviorSubject<MediaItem?>.seeded(null);

  final List<String> commands = <String>[];

  /// D1: المشغّل الحقيقي بيعلن المدة على `durationStream` وحده.
  final StreamController<Duration?> _trackDuration =
      StreamController<Duration?>.broadcast();

  @override
  Stream<Duration?> get trackDurationStream => _trackDuration.stream;

  /// يحاكي `durationStream`: null عند تبديل السورة، وقيمة لما تُعرف.
  void announceDuration(Duration? duration) => _trackDuration.add(duration);

  /// كل طلبات الانتقال المسجّلة (عيب ع٢: استكمال من موضع الوقوف).
  final List<Duration> seeks = <Duration>[];

  @override
  Future<void> addQueueItem(MediaItem item) async {
    queue.add(<MediaItem>[...queue.value, item]);
  }

  @override
  Future<void> insertQueueItem(int index, MediaItem item) async {
    final list = <MediaItem>[...queue.value]..insert(index, item);
    queue.add(list);
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    final list = <MediaItem>[...queue.value]..removeAt(index);
    queue.add(list);
  }

  @override
  Future<void> customAction(String name, [Map<String, dynamic>? extras]) async {
    commands.add(name);
    if (name == 'removeAll' || name == 'clear') {
      queue.add(<MediaItem>[]);
      // زي المشغّل الحقيقي: «clear» بس هي اللي بتفضّي العنصر الحالي (حذف
      // الكل). «removeAll» إعادة بناء داخلية للقائمة، والعنصر بيتحدّد تاني.
      if (name == 'clear') mediaItem.add(null);
    }
    if (name == 'move' && extras != null) {
      final list = <MediaItem>[...queue.value];
      final item = list.removeAt(extras['oldIndex'] as int);
      list.insert(extras['newIndex'] as int, item);
      queue.add(list);
    }
  }

  @override
  Future<void> play() async {
    commands.add('play');
  }

  @override
  Future<void> pause() async {
    commands.add('pause');
  }

  @override
  Future<void> stop() async {
    commands.add('stop');
  }

  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
  }

  @override
  Future<void> skipToNext() async {
    commands.add('skipToNext');
  }

  @override
  Future<void> skipToPrevious() async {
    commands.add('skipToPrevious');
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    commands.add('skipToQueueItem:$index');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

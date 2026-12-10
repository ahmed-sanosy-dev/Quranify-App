import 'package:audio_service/audio_service.dart';
import 'package:rxdart/rxdart.dart';

/// بديل بسيط لمشغّل الصوت: يحفظ قائمة التشغيل في الذاكرة ويسجّل الأوامر.
///
/// يُستخدم لاختبار منطق قائمة التشغيل بدون جهاز ولا شبكة.
class FakeAudioHandler implements AudioHandler {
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
    if (name == 'move' && extras != null) {
      final list = <MediaItem>[...queue.value];
      final item = list.removeAt(extras['oldIndex'] as int);
      list.insert(extras['newIndex'] as int, item);
      queue.add(list);
    }
  }

  @override
  Future<void> play() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> seek(Duration position) async {
    seeks.add(position);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}


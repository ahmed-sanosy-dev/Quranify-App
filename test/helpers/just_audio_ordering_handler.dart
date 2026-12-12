import 'package:audio_service/audio_service.dart';
import 'package:quran_fi/services/audio_handler.dart' show mediaItemAt;

import 'fake_audio_handler.dart';

/// مشغّل بيبعت الأحداث بنفس ترتيب just_audio في أول تشغيل:
/// حدث الفهرس (`currentIndexStream`) الأول، وبعده حدث القائمة
/// (`sequenceStateStream`). وبيزامن `mediaItem` بنفس منطق المشغّل الحقيقي
/// (`mediaItemAt` من مستمع القائمة ومستمع الفهرس).
class JustAudioOrderingHandler extends FakeAudioHandler {
  final List<MediaItem> _items = <MediaItem>[];
  int? _currentIndex;

  void _emitCurrentIndex(int? index) {
    _currentIndex = index;
    // مستمع currentIndexStream في المشغّل الحقيقي.
    if (queue.value.isNotEmpty)
      mediaItem.add(mediaItemAt(queue.value, _currentIndex));
  }

  void _emitQueue(List<MediaItem> items) {
    queue.add(items);
    // مستمع sequenceStateStream في المشغّل الحقيقي (الإصلاح).
    final item = mediaItemAt(queue.value, _currentIndex);
    if (item != null) mediaItem.add(item);
  }

  @override
  Future<void> addQueueItem(MediaItem item) async {
    _items.add(item);
    // الترتيب الحقيقي: الفهرس بيتغيّر الأول، والقائمة توصل بعده.
    _emitCurrentIndex(_items.length - 1);
    _emitQueue(List<MediaItem>.of(_items));
  }

  @override
  Future<void> insertQueueItem(int index, MediaItem item) async {
    _items.insert(index, item);
    _emitQueue(List<MediaItem>.of(_items));
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    commands.add('skipToQueueItem:$index');
    _emitCurrentIndex(index);
  }

  @override
  Future<void> play() async {
    // المشغّل الحقيقي `play()` ما بتبعتش حدث فهرس ولا بتحط `mediaItem`؛
    // لو خليت الفيك يبعتها هيداري العيب.
    commands.add('play');
  }
}

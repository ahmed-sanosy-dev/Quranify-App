import 'dart:async';
import 'dart:developer' as developer;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:quran_fi/services/audio_handler.dart';
import 'package:quran_fi/services/playback_speed.dart';

/// معالج صوت مؤقت يسمح للواجهة بالظهور قبل أن تجهز خدمة الصوت.
///
/// العيب اللي بيصلحه (١٠ ديسمبر ٢٠٢٦، عيب «تجمد المشغل» عند أحمد):
/// `main()` كان بيعمل `await` لتهيئة خدمة الصوت **قبل** `runApp`. بعد إيقاف
/// التطبيق إجباريًا وهو بيشغّل تلاوة، الخدمة الأمامية بتكون مقتولة وطلب
/// إعادة ربطها ممكن يعلّق، فالشاشة كانت تتجمد لحد ما المهلة تخلص (٨ ثواني)
/// وبعدها تفتح بمعالج صامت والاستماع يبقى ميت.
///
/// الحل هنا: الواجهة بترسم فورًا، والتهيئة بتحصل في الخلفية، وكل نداء بيتحفظ
/// ويتنفّذ على المعالج الحقيقي أول ما يجهز. مفيش انتظار في مسار الفتح.
class DeferredAudioHandler extends BaseAudioHandler
    implements RecitationSpeedSink {
  /// دالة تبدأ التهيئة (أو تعيد المحاولة) وترجع المعالج الحقيقي.
  Future<AudioHandler> Function()? ensureReady;

  AudioHandler? _inner;
  Future<AudioHandler>? _inFlight;
  final List<Future<void> Function(AudioHandler)> _pending = [];

  /// آخر خطأ تهيئة — يُطبع في اللوج ويُعرض للتشخيص.
  final ValueNotifier<Object?> initError = ValueNotifier<Object?>(null);

  bool get isReady => _inner != null;

  /// فهرس المشغّل الداخلي (تشخيص فقط).
  int? get debugCurrentIndex {
    final inner = _inner;
    if (inner is MyAudioHandler) return inner.debugCurrentIndex;
    return null;
  }

  /// هوية المعالج الداخلي (تشخيص فقط: هل فيه أكتر من نسخة؟).
  int? get debugInnerIdentity {
    final inner = _inner;
    return inner == null ? null : identityHashCode(inner);
  }

  /// عدد النداءات المنتظرة للتهيئة (للتشخيص والاختبارات).
  int get pendingCount => _pending.length;

  /// يشغّل سورة برقمها من الكتالوج (بيستخدمه «التالي»/«السابق» في المشغّل).
  Future<bool> Function(int surahId)? _playSurahById;

  void installPlaySurahById(Future<bool> Function(int surahId)? play) {
    _playSurahById = play;
    final inner = _inner;
    if (inner is MyAudioHandler) inner.playSurahById = play;
  }

  void attach(AudioHandler inner) {
    if (identical(_inner, inner)) return;
    _inner = inner;
    if (inner is MyAudioHandler) inner.playSurahById = _playSurahById;
    inner.playbackState.listen(playbackState.add, onError: _ignoreError);
    inner.mediaItem.listen(mediaItem.add, onError: _ignoreError);
    inner.queue.listen(queue.add, onError: _ignoreError);
    for (final op in List<Future<void> Function(AudioHandler)>.of(_pending)) {
      unawaited(op(inner));
    }
    _pending.clear();
  }

  static void _ignoreError(Object error) {
    if (kDebugMode) {
      developer.log('deferred audio: stream error $error',
          name: 'tarteel.audio');
    }
  }

  Future<AudioHandler?> _resolve() async {
    final ready = _inner;
    if (ready != null) return ready;
    final start = ensureReady;
    if (start == null) return null;
    try {
      final handler = await (_inFlight ??= start());
      _inFlight = null;
      attach(handler);
      return handler;
    } catch (error, stack) {
      _inFlight = null;
      initError.value = error;
      developer.log('deferred audio: init failed: $error',
          name: 'tarteel.audio', error: error, stackTrace: stack);
      return null;
    }
  }

  void _run(Future<void> Function(AudioHandler) op) {
    final inner = _inner;
    if (inner != null) {
      unawaited(op(inner));
      return;
    }
    _pending.add(op);
    unawaited(_resolve());
  }

  @override
  Future<void> play() async => _run((h) => h.play());

  @override
  Future<void> pause() async => _run((h) => h.pause());

  @override
  Future<void> stop() async => _run((h) => h.stop());

  @override
  Future<void> fastForward() async => _run((h) => h.fastForward());

  @override
  Future<void> rewind() async => _run((h) => h.rewind());

  @override
  Future<void> seek(Duration position) async {
    final inner = _inner;
    if (inner != null) {
      await inner.seek(position);
      return;
    }
    _pending.add((h) => h.seek(position));
    unawaited(_resolve());
  }

  // R2-١/٢: التالي والسابق لازم ينتظروا التنفيذ الفعلي. قبل كده كانوا
  // بيرجعوا فورًا والنداء بيتبعت في الخلفية، فالواجهة ما كانتش عارفة إن فيه
  // تبديل شغّال ولا إمتى خلص.
  @override
  Future<void> skipToNext() async {
    final inner = _inner;
    if (inner != null) {
      await inner.skipToNext();
      return;
    }
    _pending.add((h) => h.skipToNext());
    unawaited(_resolve());
  }

  @override
  Future<void> skipToPrevious() async {
    final inner = _inner;
    if (inner != null) {
      await inner.skipToPrevious();
      return;
    }
    _pending.add((h) => h.skipToPrevious());
    unawaited(_resolve());
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    final inner = _inner;
    if (inner != null) {
      await inner.skipToQueueItem(index);
      return;
    }
    _pending.add((h) => h.skipToQueueItem(index));
    unawaited(_resolve());
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async =>
      _run((h) => h.setRepeatMode(repeatMode));

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async =>
      _run((h) => h.setShuffleMode(shuffleMode));

  @override
  Future<void> addQueueItem(MediaItem item) async =>
      _run((h) => h.addQueueItem(item));

  @override
  Future<void> addQueueItems(List<MediaItem> mediaItems) async =>
      _run((h) => h.addQueueItems(mediaItems));

  @override
  Future<void> insertQueueItem(int index, MediaItem item) async =>
      _run((h) => h.insertQueueItem(index, item));

  @override
  Future<void> removeQueueItem(MediaItem item) async =>
      _run((h) => h.removeQueueItem(item));

  @override
  Future<void> removeQueueItemAt(int index) async =>
      _run((h) => h.removeQueueItemAt(index));

  /// سرعة التلاوة بتوصل للمعالج الحقيقي، وتستنى لو لسه بيتهيّأ.
  @override
  Future<void> setSpeed(double speed) async {
    final inner = _inner;
    if (inner is RecitationSpeedSink) {
      await (inner as RecitationSpeedSink).setSpeed(speed);
      return;
    }
    _pending.add((h) async {
      if (h is RecitationSpeedSink) {
        await (h as RecitationSpeedSink).setSpeed(speed);
      }
    });
    unawaited(_resolve());
  }

  @override
  Future<dynamic> customAction(String name,
      [Map<String, dynamic>? extras]) async {
    final inner = _inner;
    if (inner != null) return inner.customAction(name, extras);
    final completer = Completer<dynamic>();
    _pending.add((h) async {
      try {
        completer.complete(await h.customAction(name, extras));
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    unawaited(_resolve());
    return completer.future;
  }
}

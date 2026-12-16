import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

/// يشغّل التلاوة آية-آية ويعلّم على الآية اللي بتتقرا.
///
/// الطريقة: كل آية عنصر في طابور المشغّل نفسه (`verse:{سورة}:{آية}`) برابط
/// صوت الآية الواحدة. العنصر معرّفه مش رقم سورة، فمنطق «السورة اللي بعدها»
/// في `PageManager` ما بيشتغلش عليه — التقدّم هنا بس.
class VersePlayer {
  VersePlayer({
    required AudioHandler handler,
    required Future<Uri?> Function(int surah, int ayah) resolveUrl,
  })  : _handler = handler,
        _resolveUrl = resolveUrl;

  final AudioHandler _handler;
  final Future<Uri?> Function(int surah, int ayah) _resolveUrl;

  /// الآية اللي بتتقرا دلوقتي (null = مفيش تشغيل آية-آية).
  final ValueNotifier<int?> currentAyah = ValueNotifier<int?>(null);

  int? _surah;
  int? _lastAyah;

  /// كم مرة تتكرر الآية الواحدة: 0 = من غير تكرار، -1 = بلا نهاية.
  int _repeatTimes = 0;
  int _repeatsDone = 0;
  String _surahName = '';
  StreamSubscription<PlaybackState>? _stateSub;
  bool _advancing = false;

  bool get isActive => _surah != null;

  /// السورة اللي بتتقرا دلوقتي (مع [currentAyah] بتحدد الآية المعلَّمة).
  int? get currentSurah => _surah;

  /// ضبط تكرار الآية الجارية: 0 إيقاف، -1 بلا نهاية، وأي رقم موجب عدد المرات.
  ///
  /// التكرار بيبدأ من الآية الحالية، والعدّاد بيترجع صفر مع كل آية جديدة.
  void setRepeat(int times) {
    _repeatTimes = times;
    _repeatsDone = 0;
  }

  int get repeatTimes => _repeatTimes;

  static String itemId(int surah, int ayah) => 'verse:$surah:$ayah';

  static ({int surah, int ayah})? parseItemId(String? id) {
    if (id == null || !id.startsWith('verse:')) return null;
    final parts = id.split(':');
    if (parts.length != 3) return null;
    final surah = int.tryParse(parts[1]);
    final ayah = int.tryParse(parts[2]);
    if (surah == null || ayah == null) return null;
    return (surah: surah, ayah: ayah);
  }

  /// يبدأ التشغيل من [ayah] لحد [lastAyah] (شامل).
  Future<bool> playFrom({
    required int surah,
    required int ayah,
    required int lastAyah,
    required String surahName,
  }) async {
    _surah = surah;
    _lastAyah = lastAyah;
    _surahName = surahName;
    _repeatsDone = 0;
    _stateSub ??= _handler.playbackState.listen(_onState);
    await _handler.customAction('clear');
    final item = await _itemFor(surah, ayah, surahName);
    if (item == null) {
      await stop();
      return false;
    }
    await _handler.addQueueItem(item);
    await _handler.skipToQueueItem(0);
    currentAyah.value = ayah;
    _handler.play();
    return true;
  }

  Future<MediaItem?> _itemFor(int surah, int ayah, String surahName) async {
    final url = await _resolveUrl(surah, ayah);
    if (url == null) return null;
    return MediaItem(
      id: itemId(surah, ayah),
      title: 'سورة $surahName · آية $ayah',
      album: surahName,
      extras: <String, dynamic>{'url': url.toString()},
    );
  }

  Future<void> _onState(PlaybackState state) async {
    if (state.processingState != AudioProcessingState.completed) return;
    if (!isActive || _advancing) return;
    final surah = _surah;
    final current = currentAyah.value;
    if (surah == null || current == null) return;
    // تكرار الآية: نعيد نفس الآية بدل ما نتقدّم، لحد ما العدّاد يخلص.
    if (_repeatTimes < 0 || _repeatsDone + 1 < _repeatTimes) {
      _repeatsDone++;
      await _handler.seek(Duration.zero);
      _handler.play();
      return;
    }
    _repeatsDone = 0;
    final last = _lastAyah;
    if (last != null && current >= last) {
      // آخر آية في النطاق: وقفة عند الآخر زي نهاية السورة.
      await _handler.pause();
      await _handler.seek(Duration.zero);
      currentAyah.value = current;
      return;
    }
    _advancing = true;
    try {
      final next = current + 1;
      final item = await _itemFor(surah, next, _surahName);
      if (item == null) {
        await _handler.pause();
        return;
      }
      await _handler.customAction('clear');
      await _handler.addQueueItem(item);
      await _handler.skipToQueueItem(0);
      currentAyah.value = next;
      _handler.play();
    } finally {
      _advancing = false;
    }
  }

  /// يوقف التشغيل آية-آية ويفضّي الطابور.
  Future<void> stop() async {
    _surah = null;
    _lastAyah = null;
    _surahName = '';
    currentAyah.value = null;
    await _handler.customAction('clear');
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    _stateSub = null;
  }
}

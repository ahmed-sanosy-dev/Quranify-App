import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import 'package:quran_fi/services/word_audio.dart';

/// يشغّل التلاوة آية-آية ويعلّم على الآية اللي بتتقرا.
///
/// الطريقة: كل آية عنصر في طابور المشغّل نفسه (`verse:{سورة}:{آية}`) برابط
/// صوت الآية الواحدة. العنصر معرّفه مش رقم سورة، فمنطق «السورة اللي بعدها»
/// في `PageManager` ما بيشتغلش عليه — التقدّم هنا بس.
class VersePlayer {
  VersePlayer({
    required AudioHandler handler,
    required Future<Uri?> Function(int surah, int ayah) resolveUrl,
    Future<List<VerseWordAudio>> Function(int surah, int ayah)? resolveWords,
  })  : _handler = handler,
        _resolveUrl = resolveUrl,
        _resolveWords = resolveWords ?? _noWords;

  static Future<List<VerseWordAudio>> _noWords(int surah, int ayah) async =>
      const <VerseWordAudio>[];

  final AudioHandler _handler;
  final Future<Uri?> Function(int surah, int ayah) _resolveUrl;
  final Future<List<VerseWordAudio>> Function(int surah, int ayah)
      _resolveWords;

  /// الآية اللي بتتقرا دلوقتي (null = مفيش تشغيل آية-آية).
  final ValueNotifier<int?> currentAyah = ValueNotifier<int?>(null);

  /// الكلمة اللي بتتقرا دلوقتي في وضع كلمة-كلمة (١ = أول كلمة، null = مفيش).
  final ValueNotifier<int?> currentWord = ValueNotifier<int?>(null);

  /// وضع كلمة-كلمة: كل كلمة بتتقرا لوحدها وبتتعلَّم في الصفحة.
  ///
  /// الصوت بييجي من ملفات الكلمة-كلمة اللي الخادم نفسه بيبعتها (مش تقدير وقت
  /// جوه صوت الآية)، فالتعليم بيحصل في اللحظة اللي الكلمة صوتها بيبدأ.
  bool wordByWord = false;

  int? _surah;
  int? _lastAyah;

  /// كم مرة تتكرر الآية الواحدة: 0 = من غير تكرار، -1 = بلا نهاية.
  int _repeatTimes = 0;
  int _repeatsDone = 0;
  String _surahName = '';
  StreamSubscription<PlaybackState>? _stateSub;
  StreamSubscription<MediaItem?>? _mediaSub;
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

  /// معرّف عنصر كلمة واحدة في وضع كلمة-كلمة.
  static String wordItemId(int surah, int ayah, int word) =>
      'word:$surah:$ayah:$word';

  static ({int surah, int ayah, int word})? parseWordItemId(String? id) {
    if (id == null || !id.startsWith('word:')) return null;
    final parts = id.split(':');
    if (parts.length != 4) return null;
    final surah = int.tryParse(parts[1]);
    final ayah = int.tryParse(parts[2]);
    final word = int.tryParse(parts[3]);
    if (surah == null || ayah == null || word == null) return null;
    return (surah: surah, ayah: ayah, word: word);
  }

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
    _mediaSub ??= _handler.mediaItem.listen(_onMediaItem);
    if (wordByWord) {
      final ok = await _playWords(surah, ayah);
      if (!ok) await stop();
      return ok;
    }
    await _handler.customAction('clear');
    currentWord.value = null;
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

  /// تشغيل آية كلمة-كلمة: بنحط كل كلماتها في الطابور ورا بعض.
  ///
  /// لو الخادم مرجّعش كلمات (آية مش متاحة أو الشبكة وقعت) بنرجع لصوت الآية
  /// كاملة بدل ما نسيب المستخدم قدام تشغيل صامت.
  Future<bool> _playWords(int surah, int ayah) async {
    List<VerseWordAudio> words;
    try {
      words = await _resolveWords(surah, ayah);
    } catch (_) {
      words = const <VerseWordAudio>[];
    }
    if (words.isEmpty) {
      await _handler.customAction('clear');
      currentWord.value = null;
      final item = await _itemFor(surah, ayah, _surahName);
      if (item == null) return false;
      await _handler.addQueueItem(item);
      await _handler.skipToQueueItem(0);
      currentAyah.value = ayah;
      _handler.play();
      return true;
    }
    await _handler.customAction('clear');
    for (final word in words) {
      await _handler.addQueueItem(MediaItem(
        id: wordItemId(surah, ayah, word.position),
        title: word.text,
        album: _surahName,
        extras: <String, dynamic>{'url': word.uri.toString()},
      ));
    }
    await _handler.skipToQueueItem(0);
    currentAyah.value = ayah;
    currentWord.value = words.first.position;
    _handler.play();
    return true;
  }

  /// الكلمة اللي المشغّل واقف عليها دلوقتي (بيتحدّث مع كل عنصر كلمة).
  void _onMediaItem(MediaItem? item) {
    final word = parseWordItemId(item?.id);
    if (word == null) return;
    if (_surah == null || word.surah != _surah) return;
    if (currentAyah.value != word.ayah) currentAyah.value = word.ayah;
    if (currentWord.value != word.word) currentWord.value = word.word;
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
      if (wordByWord) {
        final ok = await _playWords(surah, next);
        if (!ok) await _handler.pause();
        return;
      }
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
    currentWord.value = null;
    await _handler.customAction('clear');
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    _stateSub = null;
    await _mediaSub?.cancel();
    _mediaSub = null;
  }
}

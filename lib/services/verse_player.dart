import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

import 'package:quran_fi/services/position_stream.dart';
import 'package:quran_fi/services/stall_detector.dart';
import 'package:quran_fi/services/word_audio.dart';
import 'package:quran_fi/services/word_timings.dart';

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
    Future<List<VerseWordTiming>> Function(int surah, int ayah)? resolveTimings,
  })  : _handler = handler,
        _resolveUrl = resolveUrl,
        _resolveWords = resolveWords ?? _noWords,
        _resolveTimings = resolveTimings ?? _noTimings;

  static Future<List<VerseWordAudio>> _noWords(int surah, int ayah) async =>
      const <VerseWordAudio>[];

  static Future<List<VerseWordTiming>> _noTimings(int surah, int ayah) async =>
      const <VerseWordTiming>[];

  final AudioHandler _handler;
  final Future<Uri?> Function(int surah, int ayah) _resolveUrl;
  final Future<List<VerseWordAudio>> Function(int surah, int ayah)
      _resolveWords;
  final Future<List<VerseWordTiming>> Function(int surah, int ayah)
      _resolveTimings;

  /// الآية اللي بتتقرا دلوقتي (null = مفيش تشغيل آية-آية).
  final ValueNotifier<int?> currentAyah = ValueNotifier<int?>(null);

  /// «التشغيل واقف» في وضع الآية/الكلمة — إشارة عرض بس، مفيش إيقاف
  /// (١٧ ديسمبر ٢٠٢٦). المسار ده كان من غير أي مهلة خالص.
  final ValueNotifier<bool> stalledNotifier = ValueNotifier<bool>(false);
  final StallDetector _stall = StallDetector();

  /// الكلمة اللي بتتقرا دلوقتي في وضع كلمة-كلمة (١ = أول كلمة، null = مفيش).
  final ValueNotifier<int?> currentWord = ValueNotifier<int?>(null);

  /// تقدّم الآية الجارية ٠..١ (بيتحسب من توقيتات الكلمات لما تكون معروفة).
  final ValueNotifier<double> progress = ValueNotifier<double>(0);

  /// وضع كلمة-كلمة: التعليم بيتحرّك مع الكلمة اللي صوتها شغّال.
  ///
  /// المسار الأول (الأفضل): صوت الآية للقارئ المختار زي ما هو، والتعليم من
  /// توقيتات كلمات الخادم (`segments`) — فالقارئ اللي أحمد اختاره بيفضل هو.
  /// المسار التاني: القارئ مالوش توقيتات، فبنشغّل ملفات صوت الكلمة-كلمة
  /// (قارئ ثابت في الخادم). اللي بيتفعّل بيتبان في الإعدادات، مش بيتخبّى.
  bool wordByWord = false;

  /// توقيتات كلمات الآية اللي بتتقرا (فاضية = مفيش توقيتات، بنشغّل الصوت
  /// الثابت للكلمة-كلمة).
  List<VerseWordTiming> _timings = const <VerseWordTiming>[];
  StreamSubscription<Duration>? _positionSub;

  /// آخر آية اشتغلت بالصوت الثابت (توقيتات مش متاحة للقارئ).
  bool _usedFixedWordAudio = false;
  bool get usedFixedWordAudio => _usedFixedWordAudio;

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

  /// الرقم اللي الكارت بيعرضه. `ValueNotifier` عشان الزرار يعيد رسم نفسه
  /// لوحده بدل ما الصفحة كلها تتبني من أول وجديد كل ما التكرار يتغيّر
  /// (٢٢ ديسمبر ٢٠٢٦ — إعادة بناء الصفحة كانت بتخلّي دوسة التكرار تستنى
  /// ٥ ثواني على المحاكي).
  final ValueNotifier<int> repeatTimesNotifier = ValueNotifier<int>(0);

  /// ضبط تكرار الآية الجارية: 0 إيقاف، -1 بلا نهاية، وأي رقم موجب عدد المرات.
  ///
  /// التكرار بيبدأ من الآية الحالية، والعدّاد بيترجع صفر مع كل آية جديدة.
  void setRepeat(int times) {
    _repeatTimes = times;
    _repeatsDone = 0;
    repeatTimesNotifier.value = times;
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
      final ok = await _playWordMode(surah, ayah);
      if (!ok) await stop();
      return ok;
    }
    _clearTimings();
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

  /// تشغيل آية في وضع كلمة-كلمة: بالتوقيتات لو متاحة، وإلا بالصوت الثابت.
  Future<bool> _playWordMode(int surah, int ayah) async {
    List<VerseWordTiming> timings;
    try {
      timings = await _resolveTimings(surah, ayah);
    } catch (_) {
      timings = const <VerseWordTiming>[];
    }
    if (timings.isEmpty) {
      _usedFixedWordAudio = true;
      return _playWords(surah, ayah);
    }
    _usedFixedWordAudio = false;
    await _handler.customAction('clear');
    final item = await _itemFor(surah, ayah, _surahName);
    if (item == null) return false;
    await _handler.addQueueItem(item);
    await _handler.skipToQueueItem(0);
    _timings = timings;
    currentAyah.value = ayah;
    currentWord.value = timings.first.word;
    _listenPosition();
    _handler.play();
    return true;
  }

  /// متابعة موضع الصوت وتحويله لرقم الكلمة الجارية.
  void _listenPosition() {
    if (_timings.isEmpty) {
      _positionSub?.cancel();
      _positionSub = null;
      return;
    }
    _positionSub ??= handlerPositionStream(_handler).listen(_onPosition);
  }

  /// عدّاد تشخيصي: كام حدث موضع في الثانية وكام وقت اتقضى جوه المعالج.
  ///
  /// ٢١ ديسمبر ٢٠٢٦ — الـANR على الجهاز: خيط main في
  /// `FlutterJNI.handlePlatformMessage` (Dart مشغول). قياس التخطيط للمقطع
  /// طلع ٢ms، فالشك اتحول لتيار أحداث الموضع. الرقم ده بيطبع كل ٥ ثواني على
  /// logcat عشان الرن على المحاكي يقول الحقيقة بدل التخمين.
  static int _posEvents = 0;
  static int _posMicros = 0;
  static DateTime _posWindow = DateTime.now();

  static void _reportPositions() {
    final now = DateTime.now();
    final ms = now.difference(_posWindow).inMilliseconds;
    if (ms < 5000) return;
    final perSec = _posEvents * 1000 / ms;
    final avgMicros = _posEvents == 0 ? 0 : _posMicros ~/ _posEvents;
    // ignore: avoid_print
    print('pos_events_per_sec=${perSec.toStringAsFixed(1)} '
        'pos_avg_micros=$avgMicros pos_total_ms=${_posMicros ~/ 1000}');
    _posEvents = 0;
    _posMicros = 0;
    _posWindow = now;
  }

  void _onPosition(Duration position) {
    final sw = Stopwatch()..start();
    _posEvents++;
    try {
      _onPositionInner(position);
    } finally {
      _posMicros += sw.elapsedMicroseconds;
      _reportPositions();
    }
  }

  void _onPositionInner(Duration position) {
    // ١٧ ديسمبر ٢٠٢٦: كشف الوقفة قبل أي `return` — التيار بيبعت كل ٢٠٠ms
    // حتى لو الموضع ثابت، فده المكان الوحيد اللي بيشوف السكون.
    _tickStall(position);
    if (_timings.isEmpty) return;
    final word = wordAtPosition(_timings, position);
    if (word != null && currentWord.value != word) currentWord.value = word;
    final end = _timings.last.endMs;
    if (end > 0) {
      final value = (position.inMilliseconds / end).clamp(0.0, 1.0);
      if ((progress.value - value).abs() > 0.01) progress.value = value;
    }
  }

  void _tickStall(Duration position) {
    // `valueOrNull`: التيار ممكن مايكونش اتبعتش فيه حالة لسه (مشغّل وهمي في
    // الاختبارات)، و`.value` بيرمي وقتها. من غير حالة = مش شغّال = مش واقف.
    final state = _handler.playbackState.valueOrNull;
    final stalled = _stall.tick(
      position: position,
      buffered: state?.bufferedPosition ?? Duration.zero,
      playing: state != null &&
          state.playing &&
          state.processingState != AudioProcessingState.completed,
    );
    if (stalledNotifier.value != stalled) stalledNotifier.value = stalled;
  }

  void _clearTimings() {
    _timings = const <VerseWordTiming>[];
    _positionSub?.cancel();
    _positionSub = null;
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
    _clearTimings();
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
        final ok = await _playWordMode(surah, next);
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
    progress.value = 0;
    _clearTimings();
    await _handler.customAction('clear');
  }

  Future<void> dispose() async {
    await _stateSub?.cancel();
    _stateSub = null;
    await _mediaSub?.cancel();
    _mediaSub = null;
    _clearTimings();
  }
}

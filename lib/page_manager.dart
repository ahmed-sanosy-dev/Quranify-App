import 'dart:async';
import 'dart:io' show Platform, ProcessInfo;
import 'dart:developer' as developer;

import 'package:quran_fi/services/stall_detector.dart';
import 'package:flutter/material.dart';
import 'package:quran_fi/consts/recitations.dart';
import 'package:quran_fi/consts/surahs.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/notifiers/repeat_mode_notifer.dart';
import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/tilawa_source.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'notifiers/play_button_notifier.dart';
import 'notifiers/progress_notifier.dart';
import 'services/download_manager.dart';
import 'services/last_session.dart';
import 'services/position_stream.dart';
import 'services/track_duration.dart';
import 'services/audio_handler.dart'
    show PlaybackFailureSource, MyAudioHandler, clampSeekPosition;
import 'services/deferred_audio_handler.dart';
import 'package:audio_service/audio_service.dart';
import 'services/service_locator.dart';

class PageManager {
  final _audioHandler = getIt<AudioHandler>();

  PageManager() {
    // «التالي»/«السابق» في المشغّل لما السورة مش في الطابور: المعالج ما بيعرفش
    // الكتالوج، فبيدوس على نفس المسار اللي بيختار بيه المستخدم سورة.
    final handler = _audioHandler;
    if (handler is DeferredAudioHandler) {
      handler.installPlaySurahById(playSurahById);
    } else if (handler is MyAudioHandler) {
      handler.playSurahById = playSurahById;
    }
  }

  /// يشغّل سورة برقمها من الكتالوج (مسار اختيار السورة نفسه).
  Future<bool> playSurahById(int id) async {
    for (final surah in _surahs) {
      if (surah.id != id) continue;
      await playSurah(surah);
      return true;
    }
    return false;
  }

  // Listeners: Updates going to the UI
  final currentSongTitleNotifier = ValueNotifier<String>('');

  /// معرّف العنصر اللي بيتشغّل دلوقتي (سورة أو إذاعة). لازم عشان الإذاعات
  /// اللي بنفس الاسم (محمود خليل الحصري متكرر ٣ مرات) تتعرف بمعرّفها مش
  /// باسمها.
  final currentMediaIdNotifier = ValueNotifier<String>('');

  /// اسم السورة بالعربي (name_arabic من api.quran.com) للعرض في الواجهة.
  final currentSurahArabicTitleNotifier = ValueNotifier<String>('');
  final playlistNotifier = ValueNotifier<List<String>>([]);
  final progressNotifier = ProgressNotifier();

  /// «التشغيل واقف»: الموضع والبَفَر مش بيتقدّموا. **إشارة عرض بس** —
  /// مفيش إيقاف ولا تغيير حالة (١٧ ديسمبر ٢٠٢٦).
  final ValueNotifier<bool> stalledNotifier = ValueNotifier<bool>(false);
  final StallDetector _stall = StallDetector();
  final isFirstSongNotifier = ValueNotifier<bool>(true);
  final playButtonNotifier = PlayButtonNotifier();
  final isLastSongNotifier = ValueNotifier<bool>(true);
  final isShuffleModeEnabledNotifier = ValueNotifier<bool>(false);
  final repeatModeNotifier = RepeatModeNotifer();
  final currentRecitator = ValueNotifier<Recitator>(Recitator.fromJson(
      recitations.toList().firstWhere(
          (reciter) => reciter["id"] == 7))); // Mishary Rashid Al-Afasy
  final currentSoundIndex = ValueNotifier<int>(0);
  final quranVolume = ValueNotifier<double>(1);
  final soundVolume = ValueNotifier<double>(1);
  final favoritesNotifier = ValueNotifier<List<Surah>>([]);
  final recentlyPlayedNotifier = ValueNotifier<List<Surah>>([]);
  final isChooseMode = ValueNotifier<bool>(false);
  final choosedSurahs = ValueNotifier<List<Surah>>([]);
  final sleepTimer = ValueNotifier<int>(0);

  /// عيب ع٢: آخر نقطة تشغيل محفوظة، تعرضها الرئيسية بعد إعادة فتح التطبيق.
  final resumeNotifier = ValueNotifier<LastSession?>(null);

  /// متابعة السورة اللي بعدها لما السورة تخلص (طلب أحمد ١٠ ديسمبر ٢٠٢٦).
  final autoNextNotifier = ValueNotifier<bool>(true);
  final LastSessionStore _lastSessionStore = LastSessionStore();

  /// FR-20/FR-38: آخر خطأ شبكة، والواجهة تعرضه كرسالة عربية.
  final playbackErrorNotifier = _PlaybackErrorNotifier(null);

  /// R2: رسالة قصيرة للمستخدم من غير زرار إعادة (مثال: «إنت في أول سورة»).
  final userNoticeNotifier = ValueNotifier<String?>(null);

  /// R2: العملية اللي فشلت، عشان زرار «جرّب تاني» يعيدها بنفس المعطيات.
  Future<void> Function()? _retryAction;

  /// R2: نقطة واحدة لكل فشل في المشغّل. التحميل فشل، الـstream رجع خطأ،
  /// الـtimeout عدّى، أو أي استثناء تاني: بنصنّف الخطأ، بنحفظ إعادة المحاولة،
  /// وبننبّه الواجهة (main بيسمع الـnotifier ويطلع رسالة عربية + «جرّب تاني»).
  /// القاعدة دي بدل ما كل مسار يرجع بصمت.
  void reportPlaybackFailure(Object error, {Future<void> Function()? retry}) {
    _retryAction = retry;
    final ApiErrorKind kind;
    if (error is ApiException) {
      kind = error.kind;
    } else if (error is TimeoutException) {
      kind = ApiErrorKind.network;
    } else {
      kind = ApiErrorKind.parse;
    }
    // ١٩ ديسمبر ٢٠٢٦ (مقاس على المحاكي): التلاوة كانت شغالة والصوت بيتقدّم
    // (٣٬٤٩٨ms في ١٠ ثواني) وفي نفس الوقت سنيك-بار «مفيش اتصال بالإنترنت»
    // بيطلع ويغطي شريط التقدّم. رسالة «مفيش نت» والتلاوة شغالة رسالة مضلّلة:
    // الطلب الفاشل مش هو الصوت. بنسجّلها من غير ما نبلعها، وما بنعلنهاش.
    if (kind == ApiErrorKind.network &&
        _audioHandler.playbackState.value.playing) {
      developer.log(
        'playback notice suppressed while playing: $error',
        name: 'tarteel.player',
      );
      return;
    }
    playbackErrorNotifier.value = null;
    playbackErrorNotifier.value = kind;
    if (kind == ApiErrorKind.network && retry != null) {
      _scheduleAutoRetry();
    }
  }

  /// R2: فواصل إعادة المحاولة التلقائية بعد فشل شبكة. R2 قاس إن الشبكة لما
  /// ترجع الصوت ما بيرجعش لوحده؛ بنعيد المحاولة بنفسه بفواصل متزايدة بدل ما
  /// المستخدم يفضل قاعد على شاشة ساكتة.
  static const List<Duration> _autoRetryDelays = <Duration>[
    Duration(seconds: 3),
    Duration(seconds: 8),
    Duration(seconds: 15),
  ];
  Timer? _autoRetryTimer;
  int _autoRetryAttempt = 0;

  void _scheduleAutoRetry() {
    if (_autoRetryAttempt >= _autoRetryDelays.length) return;
    _autoRetryTimer?.cancel();
    final delay = _autoRetryDelays[_autoRetryAttempt];
    _autoRetryAttempt++;
    _autoRetryTimer = Timer(delay, () async {
      final action = _retryAction;
      if (action == null) return;
      await action();
    });
  }

  /// إعادة المحاولة نجحت: بنصفّر العدّاد عشان فشل جديد يبدأ من الأول.
  void _clearAutoRetry() {
    _autoRetryTimer?.cancel();
    _autoRetryTimer = null;
    _autoRetryAttempt = 0;
  }

  /// R2: إعادة آخر عملية فشلت (زرار «جرّب تاني»).
  Future<void> retryLastAction() async {
    final action = _retryAction;
    _retryAction = null;
    if (action == null) return;
    await action();
  }

  Timer? _timer;

  List<MediaItem> get playlist => _audioHandler.queue.value;

  /// هوية معالج الصوت اللي `PageManager` شايفه (تشخيص فقط).
  int get debugHandlerIdentity => identityHashCode(_audioHandler);

  /// رقم السورة اللي بتتسمع دلوقتي، أو null لو مفيش حاجة.
  int? get currentSurahId {
    final id = _audioHandler.mediaItem.value?.id;
    return id == null ? null : int.tryParse(id);
  }

  /// اسم السورة العربي اللي بتتسمع دلوقتي.
  String get currentSurahArabicTitle => currentSurahArabicTitleNotifier.value;

  // all surahs
  final List<Surah> _surahs = List.generate(
      allSurahs.length, (index) => Surah.fromJson(allSurahs[index]));

  // all recitators
  final List<Recitator> _recitators = List.generate(
      recitations.length, (index) => Recitator.fromJson(recitations[index]));

// Method to set sleep timer, so that audio stops automatically after given time
  void setSleepTimer(int minutes) {
    _audioHandler.customAction("setSleepTimer", {"minutes": minutes});
    sleepTimer.value = minutes;
    _timer?.cancel();
    _timer = Timer.periodic(
      const Duration(minutes: 1),
      (timer) {
        sleepTimer.value--;
        if (sleepTimer.value == 0) timer.cancel();
      },
    );
  }

// choose Surah function for choose mode
  void chooseSurah(Surah surah) {
    if (isChooseMode.value) {
      if (choosedSurahs.value.contains(surah)) {
        choosedSurahs.value.remove(surah);
      } else {
        choosedSurahs.value.add(surah);
      }
      choosedSurahs.value = choosedSurahs.value.toList();
    }
  }

// activated/deactivates choose mode
  void switchChooseMode() {
    isChooseMode.value = !isChooseMode.value;
    if (!isChooseMode.value) {
      choosedSurahs.value.clear();
    }
  }

  Future _initFavorites() async {
    favoritesNotifier.value = await SharedPrefs.getFavorites();
  }

  Future _initRecentlyPlayed() async {
    recentlyPlayedNotifier.value = await SharedPrefs.getRecentlyPlayed();
  }

  /// عيب ع٢: بعد إعادة الفتح، الرئيسية تعرف آخر سورة وموضع الوقوف.
  Future _initLastSession() async {
    final saved = await _lastSessionStore.load();
    if (saved == null) return;
    if (saved.positionMs < 3000) {
      await _selectQueueItemForSurah(saved.surahId);
      return;
    }
    final total = saved.totalMs;
    if (total != null && total > 0 && saved.positionMs >= total - 5000) {
      // السورة كانت خلصت: مفيش حاجة نكمّل منها.
      await _lastSessionStore.clear();
      await _selectQueueItemForSurah(saved.surahId);
      return;
    }
    // لازم `resumeNotifier` يتظبط **قبل** اختيار عنصر الطابور: اختيار العنصر
    // بيغيّر `mediaItem` وبيشغّل استرجاع الموضع، والاسترجاع بيستشير
    // `resumeNotifier` عشان يعرف السورة دي هي اللي كانت شغالة ولا لأ.
    resumeNotifier.value = saved;
    // R6: المشغّل كان بيرجع على العنصر الأول بعد إعادة الفتح حتى لو الـsession
    // فيها سورة تانية. بنحدّد فهرس السورة المحفوظة في الطابور المسترجع.
    await _selectQueueItemForSurah(saved.surahId);
  }

  /// يشغّل آخر سورة من الموضع المحفوظ. بيرجع false لو مفيش حاجة محفوظة.
  Future<bool> resumeLast() async {
    final saved = resumeNotifier.value;
    if (saved == null) return false;
    final surah = _surahs.firstWhere((item) => item.id == saved.surahId,
        orElse: () => Surah(
            id: saved.surahId,
            title: saved.surahTitle,
            arabicTitle: saved.arabicTitle));
    await playSurah(surah);
    return true;
  }

  // updates favorites list to newFavorites parameter
  Future changeFavorites(List<Surah> newFavorites) async {
    favoritesNotifier.value = newFavorites.toList();
    await SharedPrefs.setFavorites(newFavorites);
  }

  /// will add chosen surahs to favorites if one of the chosen surahs is not already in favorites
  /// else it will remove all chosen surahs from favorites
  Future addChosenSurahsToFavorites() async {
    final favorites = favoritesNotifier.value;
    final chosen = choosedSurahs.value;

    // returns true if all surahs are already in favorites
    bool allInFavorites = !chosen.every(
      (surah) => !favorites.contains(surah),
    );

    if (allInFavorites) {
      favorites.removeWhere((surah) => chosen.contains(surah));
    } else {
      chosen.removeWhere((surah) => favorites.contains(surah));
      favoritesNotifier.value.addAll(choosedSurahs.value);
    }

    changeFavorites(favoritesNotifier.value);
  }

  Future<void> changeRecitator(int id) async {
    // R6: تغيير القارئ والمشغّل **موقوف** كان بيبدأ تشغيل لوحده: الدالة
    // كانت بتنادي `play()` في الآخر مهما كانت الحالة. القاعدة: بدّل
    // المصدر واحفظ السورة والموضع، وسيب حالة التشغيل زي ما هي.
    // R6: `playbackState.playing` على الويب بيفضل true بعد الإيقاف، فالحارس
    // كان بيقراها «شغّال» ويشغّل من جديد. المصدر الوحيد للحالة الظاهرة هو
    // playButtonNotifier (نفس اللي الزرار بيعرضه).
    final wasPlaying = playButtonNotifier.value == ButtonState.playing;
    final current = _audioHandler.mediaItem.value;
    final surahId = currentSurahId;
    final position = progressNotifier.value.current;
    final total = progressNotifier.value.total;

    currentRecitator.value = _recitators.firstWhere(
      (element) => element.id == id,
    );

    await _loadNewPlaylist();

    // R6: بعد إعادة البناء كان المشغّل بيرجع لأول عنصر في الطابور (خصوصًا
    // وهو شغال). بنحدّد عنصر نفس السورة، ونرجّع الموضع **بالنسبة** لأن مدة
    // السورة بتختلف من قارئ لقارئ (البقرة ٧٢٦٤ ث للعفاسي و١١٩٧٢ للحصري):
    // الموضع المطلق كان بيودّي لمكان تاني خالص في السورة.
    if (surahId != null && current != null) {
      var index = _audioHandler.queue.value
          .indexWhere((item) => _surahNumberOf(item) == surahId);
      if (index < 0) {
        index = await _ensureSurahInQueue(surahId);
      }
      if (index >= 0) {
        _lastRestoredId = current.id;
        _skipRestoreForSurah = surahId;
        await _audioHandler.skipToQueueItem(index);
        // R2: لازم نستنى المشغّل يعلن العنصر الجديد فعلًا قبل أي تشغيل أو
        // seek — وإلا الـseek بيروح للعنصر القديم والانتقال بيتم في نصه.
        await _waitForCurrentItem(current.id);
        if (wasPlaying) {
          play();
        } else {
          // المشغّل ممكن يبدأ من نفسه بعد إعادة البناء: نوقفه صريحًا ونأكد
          // إن الصوت وقف فعلًا (النداء الأول كان بيضيع وقت البناء).
          await _audioHandler.pause();
          for (var i = 0; i < 10; i++) {
            if (!_audioHandler.playbackState.value.playing) break;
            await Future<void>.delayed(const Duration(milliseconds: 100));
            await _audioHandler.pause();
          }
          playButtonNotifier.value = ButtonState.paused;
        }
        if (position > Duration.zero) {
          if (total > Duration.zero) {
            _pendingSeekRatio = position.inMilliseconds / total.inMilliseconds;
            _pendingSeekItemId = current.id;
          } else {
            await _restoreAfterReload(position, current.id);
          }
        }
        if (!wasPlaying) playButtonNotifier.value = ButtonState.paused;
        return;
      }
    }

    // R2: لو السورة مش في الطابور الجديد، ممنوع نشغّل من الفهرس صفر —
    // ده اللي بيخلي المستخدم يسمع سورة تانية. بنوقف ونبلّغ.
    await _audioHandler.pause();
    playButtonNotifier.value = ButtonState.paused;
    reportPlaybackFailure(
      const ApiException(ApiErrorKind.network, 'تعذّر تبديل القارئ'),
      retry: _retryCurrentSurah,
    );
  }

  /// يحدّد عنصر السورة في الطابور من غير تشغيل (بعد استرجاع القائمة).
  Future<void> _selectQueueItemForSurah(int surahId) async {
    final index = _audioHandler.queue.value
        .indexWhere((item) => _surahNumberOf(item) == surahId);
    if (index < 0) {
      return;
    }
    await _audioHandler.skipToQueueItem(index);
  }

  /// R2: لو السورة الحالية مش في الطابور المُعاد بناؤه، بنضيفها بنفسها
  /// (برابط القارئ الجديد) بدل ما نعيد بناء طابور ناقص ونشغّل غلط.
  Future<int> _ensureSurahInQueue(int surahId) async {
    Surah? surah;
    for (final candidate in _surahs) {
      if (candidate.id == surahId) {
        surah = candidate;
        break;
      }
    }
    if (surah == null) return -1;
    try {
      final url = await _urlFor(surah);
      await _audioHandler.addQueueItem(MediaItem(
        id: surah.id.toString().padLeft(3, "0"),
        album: reciterNameAr(currentRecitator.value.name),
        // الاسم العربي: الإشعار والودجت بيقروا `title`، واللاتيني كان بيطلع لهم.
        title: surah.arabicTitle.isEmpty ? surah.title : surah.arabicTitle,
        extras: {"url": url, "arabicTitle": surah.arabicTitle},
      ));
      // R2: الإضافة والقراءة لازم يكونوا على نفس القائمة. المشغّل بيحدّث
      // `queue` بعد الإضافة بميكرو-لحظة، فقراءة واحدة كانت بترجّع -1.
      for (var i = 0; i < 20; i++) {
        final index = _audioHandler.queue.value
            .indexWhere((item) => _surahNumberOf(item) == surahId);
        if (index >= 0) {
          return index;
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return -1;
    } catch (error) {
      return -1;
    }
  }

  /// يستنى لحد ما المشغّل يعلن العنصر المطلوب (أو مهلة قصيرة).
  Future<void> _waitForCurrentItem(String itemId) async {
    for (var i = 0; i < 30; i++) {
      if (_audioHandler.mediaItem.value?.id == itemId) return;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  /// نسبة الموضع المطلوب استرجاعها بعد تبديل القارئ (٠..١)، بتتطبق أول ما
  /// تبقى مدة المقطع الجديد معروفة — وبس لو المقطع الحالي هو المتوقع.
  double? _pendingSeekRatio;
  String? _pendingSeekItemId;

  void _applyPendingSeekRatio(Duration total) {
    final ratio = _pendingSeekRatio;
    if (ratio == null || total <= Duration.zero) return;
    final expected = _pendingSeekItemId;
    if (expected != null && _audioHandler.mediaItem.value?.id != expected) {
      return;
    }
    _pendingSeekRatio = null;
    _pendingSeekItemId = null;
    final target = Duration(
        milliseconds: (total.inMilliseconds * ratio)
            .round()
            .clamp(0, total.inMilliseconds));
    unawaited(_audioHandler.seek(target));
  }

  Future<void> _initDefaultRecitator() async {
    final int? defaultRecitatorId = await SharedPrefs.getDefaultRecitator();
    if (defaultRecitatorId == null) {
      currentRecitator.value = Recitator.fromJson(
          recitations.toList().firstWhere((reciter) => reciter["id"] == 7));
    } else {
      setDefaultRecitator(defaultRecitatorId, init: true);
    }
  }

  /// Method to change the default recitator by the id of the recitator
  Future<void> setDefaultRecitator(int recitatorId, {bool init = false}) async {
    currentRecitator.value = recitators.firstWhere(
      (recitator) => recitator.id == recitatorId,
    );

    if (!init) {
      // R2-٦: تغيير القارئ كان بيرجّع السورة للبداية. بنمسك السورة والثانية
      // الحالية، نبني القائمة على القارئ الجديد، ونكمّل من نفس الموضع.
      final current = _audioHandler.mediaItem.value;
      final position = progressNotifier.value.current;
      final wasPlaying = _audioHandler.playbackState.value.playing;
      stop();
      await _loadNewPlaylist();
      if (current != null && _surahNumberOf(current) != null) {
        final index = _audioHandler.queue.value
            .indexWhere((item) => item.id == current.id);
        if (index >= 0) {
          // مفيش استرجاع لموضع قديم محفوظ: إحنا اللي بنرجّع الموضع.
          _lastRestoredId = current.id;
          _skipRestoreForSurah = int.tryParse(current.id);
          await _audioHandler.skipToQueueItem(index);
          await _restoreAfterReload(position, current.id);
        }
      }
      if (wasPlaying) play();
    }
  }

  Future _loadNewPlaylist() async {
    final recitator = currentRecitator.value;

    // الإذاعة في القائمة معرّفها مش رقم سورة، فبنبني القائمة من السور بس.
    final newMediaItems = playlist
        .where((item) => _surahNumberOf(item) != null)
        .map((item) async {
      final String url;
      try {
        url = await getIt<TilawaSource>()
            .urlFor(reciterId: recitator.id, surahNumber: int.parse(item.id));
      } on ApiException catch (e) {
        playbackErrorNotifier.value = e.kind;
        rethrow;
      }

      return MediaItem(
          id: item.id,
          title: item.title,
          album: item.album,
          artist: reciterNameAr(recitator.name),
          artUri: item.artUri,
          extras: {
            "url": url,
            "arabicTitle": item.extras?["arabicTitle"] ?? ""
          });
    }).toList();

    await _audioHandler.customAction("removeAll");

    for (var element in newMediaItems) {
      await _audioHandler.addQueueItem(await element);
    }
  }

  void setSoundIndex(int index) async {
    currentSoundIndex.value = index;
    _audioHandler.customAction("setSoundIndex", {"index": index});
  }

  void setSoundVolume(double volume) {
    soundVolume.value = volume;
    _audioHandler.customAction("setSoundVolume", {"volume": volume});
  }

  /// R6: نحفظ ترتيب قائمة التشغيل كل ما تتغيّر، ونرجّعها عند الفتح.
  Future<void> _persistPlaylist() async {
    final ids =
        _audioHandler.queue.value.map(_surahNumberOf).whereType<int>().toList();
    if (ids.isEmpty) return;
    await _lastSessionStore.savePlaylist(ids);
  }

  /// استرجاع القائمة + تحديد الفهرس من **الـsession المحفوظة** (مش من أول
  /// عنصر في القائمة). R6: الترتيب كان بيخلي إضافة عناصر الطابور تكتب
  /// session جديدة (السورة الأولى) قبل ما نقرا الـsession القديمة، فالفهرس
  /// كان بيطلع صفر دايمًا.
  Future<void> _restoreQueueAndSession() async {
    final saved = await _lastSessionStore.load();
    await _restorePlaylist();
    if (saved == null) return;
    // إضافة عناصر الطابور بتحرّك mediaItem فبيكتب session جديدة (السورة
    // الأولى). بنرجّع المحفوظة الأول، وبعدين نحدد فهرسها.
    await _lastSessionStore.save(saved);
    await _selectQueueItemForSurah(saved.surahId);
  }

  /// يرجّع القائمة المحفوظة في الطابور من غير تشغيل.
  Future<void> _restorePlaylist() async {
    final ids = await _lastSessionStore.loadPlaylist();
    if (ids.isEmpty) return;
    if (_audioHandler.queue.value.isNotEmpty) return;
    for (final id in ids) {
      Surah? surah;
      for (final candidate in _surahs) {
        if (candidate.id == id) {
          surah = candidate;
          break;
        }
      }
      if (surah == null) continue;
      try {
        final url = await _urlFor(surah);
        await _audioHandler.addQueueItem(MediaItem(
          id: surah.id.toString().padLeft(3, "0"),
          album: reciterNameAr(currentRecitator.value.name),
          // الاسم العربي: الإشعار والودجت بيقروا `title`، واللاتيني كان بيطلع لهم.
          title: surah.arabicTitle.isEmpty ? surah.title : surah.arabicTitle,
          extras: {"url": url, "arabicTitle": surah.arabicTitle},
        ));
      } catch (error) {}
    }
  }

  void _listenToChangesInPlaylist() {
    _audioHandler.queue.listen((playlist) {
      if (playlist.isEmpty) {
        playlistNotifier.value = [];
        currentSongTitleNotifier.value = '';
        currentSurahArabicTitleNotifier.value = '';
      } else {
        final newList = playlist.map((item) => item.title).toList();
        playlistNotifier.value = newList;
        unawaited(_persistPlaylist());
      }
      _updateSkipButtons();
    });
  }

  void _listenToPlaybackState() {
    _audioHandler.playbackState.listen((playbackState) {
      final isPlaying = playbackState.playing;
      final processingState = playbackState.processingState;
      if (processingState == AudioProcessingState.loading ||
          processingState == AudioProcessingState.buffering) {
        _markPlaybackProgress();
        playButtonNotifier.value = ButtonState.loading;
      } else if (processingState == AudioProcessingState.completed) {
        // عيب «المتابعة للسورة اللي بعدها مش بيشتغل» (أحمد، ١٠ ديسمبر ٢٠٢٦):
        // هنا كان `seek(0)` ثم `pause()`، فآخر السورة كان بيرجّع للأول ويقف
        // بدل ما يكمّل. القرار بقى في `_handleCompletion`.
        _handleCompletion();
      } else if (!isPlaying) {
        playButtonNotifier.value = ButtonState.paused;
      } else {
        // R6: لو الشاشة عرضت «شغّال» والمشغّل موقوف، السطر ده بيقول مين
        // بلّغ الحالة — المشغّل نفسه مش واجهة تانية.
        if (playButtonNotifier.value != ButtonState.playing) {}
        playButtonNotifier.value = ButtonState.playing;
      }
    });
  }

  /// السورة اللي المفروض تبدأ من أولها (متابعة)، مش من موضع قديم محفوظ.
  int? _skipRestoreForSurah;

  bool _handlingCompletion = false;

  /// السورة اللي اتعالجت نهايتها، عشان بثّ الحالة المتكرر ما يكرّرش المتابعة.
  int? _completionHandledFor;

  /// نهاية السورة: تكرار واحدة، أو السورة اللي بعدها، أو وقفة عند الآخر.
  Future<void> _handleCompletion() async {
    if (_handlingCompletion) return;
    final id = currentSurahId;
    if (id != null && _completionHandledFor == id) return;
    _completionHandledFor = id;
    _handlingCompletion = true;
    try {
      if (repeatModeNotifier.value == RepeatModeState.one) {
        _completionHandledFor = null;
        await _audioHandler.seek(Duration.zero);
        _audioHandler.play();
        return;
      }
      final canContinue =
          autoNextNotifier.value && id != null && id < _surahs.last.id;
      if (canContinue) {
        final next = _surahs.firstWhere((surah) => surah.id == id + 1,
            orElse: () => _surahs.last);
        _skipRestoreForSurah = next.id;
        playButtonNotifier.value = ButtonState.loading;
        await playSurah(next);
        return;
      }
      // آخر سورة في المصحف أو المتابعة مقفولة: وقفة عند آخر لحظة.
      await _audioHandler.pause();
      playButtonNotifier.value = ButtonState.paused;
      await _lastSessionStore.clear();
      resumeNotifier.value = null;
    } finally {
      _handlingCompletion = false;
    }
  }

  /// آخر لحظة حُفظ فيها الموضع، لتقليل الكتابة على التخزين (FR-18).
  DateTime _lastPositionSave = DateTime.fromMillisecondsSinceEpoch(0);

  void _listenToCurrentPosition() {
    handlerPositionStream(_audioHandler).listen((Duration position) {
      _saveCurrentPosition(position);
      // ١٧ ديسمبر ٢٠٢٦: نفس التيار بيغذّي كاشف الوقفة — الموضع والبَفَر
      // والحالة من نفس المصدر اللي الشريط بيقرا منه.
      final playing =
          _audioHandler.playbackState.value.playing &&
              _audioHandler.playbackState.value.processingState !=
                  AudioProcessingState.completed;
      final stalled = _stall.tick(
        position: position,
        buffered: _audioHandler.playbackState.value.bufferedPosition,
        playing: playing,
      );
      if (stalledNotifier.value != stalled) stalledNotifier.value = stalled;
      final oldState = progressNotifier.value;
      // D2: الشريط ما يعرضش موضع أكبر من المدة الحقيقية.
      final total = oldState.total;
      final shown =
          (total > Duration.zero && position > total) ? total : position;
      progressNotifier.value = ProgressBarState(
        current: shown,
        buffered: oldState.buffered,
        total: oldState.total,
      );
    });
  }

  void _listenToBufferedPosition() {
    _audioHandler.playbackState.listen((playbackState) {
      final oldState = progressNotifier.value;
      if (playbackState.bufferedPosition > oldState.buffered) {
        _markPlaybackProgress();
      }
      progressNotifier.value = ProgressBarState(
          current: oldState.current,
          buffered: playbackState.bufferedPosition,
          total: oldState.total);
    });
  }

  /// مدة السورة لشريط التقدّم.
  ///
  /// عيب «تجمد المشغل» (أحمد، ١٠ ديسمبر ٢٠٢٦): الكود القديم كان بيبني
  /// `AudioPlayer` جديد مع كل عنصر تلاوة تظهر مدته مجهولة، ويفتح بيه نفس رابط
  /// السورة من الشبكة لمجرد قراءة المدة، وبعدها `dispose()` بلا `await`.
  /// البقرة (~ساعتين) معناها اتصال تانٍ بحجم الملف كله ينافس التشغيل على
  /// الشبكة والمعالج، ومشغّل جديد لكل انتقال بين السور يتراكم بلا تحرير.
  /// هنا: المدة بتيجي من المشغّل نفسه (`durationStream` في المعالج)، ولو ما
  /// جاتش بعد ثانية ونص بنقراها مرة واحدة بمشغّل واحد مشترك.
  StreamSubscription<Duration?>? _trackDurationSub;
  String? _durationItemKey;

  /// هوية المقطع لمدة الشريط: رابط البث لو موجود، وإلا المعرّف.
  ///
  /// مهم: معرّف العنصر عندنا رقم السورة، فالفاتحة عند قارئين ليها نفس
  /// المعرّف. الرابط هو اللي بيفرّق بينهم، وهو اللي بيمنع مدة قارئ تظهر
  /// على قارئ تاني.
  static String _durationKeyOf(MediaItem item) {
    final url = item.extras?['url'];
    if (url is String && url.isNotEmpty) return url;
    return item.id;
  }

  /// مدد اتأكدت من المشغّل نفسه لكل مقطع (id ← مدة). بتستعمل كحارس هوية:
  /// قيمة معروفة لمقطع ما تتغلبش على قيمة مجهولة لنفس المقطع.
  final Map<String, Duration> _confirmedDurations = <String, Duration>{};

  /// D1/D2 (إعادة قياس R6 على fc05271): «المصدر الوحيد durationStream» كان
  /// انحدار: على الويب المشغّل ما بيعلنش المدة أبدًا، فالشريط وقع على
  /// ٠:٠٠/٠:٠٠ والصوت شغال. القاعدة الجديدة: مصدرين، بشرط الهوية.
  ///   • المشغّل نفسه (`durationStream`) لما يعلن مدة للمقطع الحالي،
  ///     بقت هي المرجع وبتتحفظ في `_confirmedDurations`.
  ///   • `MediaItem.duration` بتتقبل لو المقطع لسه ما اتأكدش من المشغّل،
  ///     ولو عندنا مدة مؤكدة لنفس المقطع بنستعملها ونضرب القيمة الجديدة عرض
  ///     الحائط — دي حالة المقطع الجديد اللي بيوصل شايل مدة اللي قبله.
  void _listenToTotalDuration() {
    if (_audioHandler is TrackDurationSource) {
      final source = _audioHandler as TrackDurationSource;
      _trackDurationSub ??= source.trackDurationStream.listen((duration) {
        final id = _durationItemKey;
        if (id == null) return;
        if (duration == null || duration <= Duration.zero) return;
        _confirmedDurations[id] = duration;
        _setTotal(duration);
      });
    }
    _audioHandler.mediaItem.listen((mediaItem) {
      if (mediaItem == null) return;
      final key = _durationKeyOf(mediaItem);
      if (key != _durationItemKey) {
        // مقطع جديد: صفّر، وبعدين أول قيمة تخص المقطع الجديد هي اللي تتحسب.
        _durationItemKey = key;
        _setTotal(Duration.zero);
      }
      final confirmed = _confirmedDurations[key];
      if (confirmed != null) {
        _setTotal(confirmed);
        return;
      }
      final claimed = mediaItem.duration;
      if (claimed != null && claimed > Duration.zero) {
        // حارس الهوية: لو المدة دي متأكدة لمقطع تاني، فالعنصر ده شايل مدة
        // المقطع اللي قبله (اللي بيحصل فعليًا مع just_audio) — تترمي.
        final belongsToAnotherItem = _confirmedDurations.entries
            .any((entry) => entry.key != key && entry.value == claimed);
        if (!belongsToAnotherItem) {
          _setTotal(claimed);
        }
      }
    });
  }

  void _setTotal(Duration total) {
    final oldState = progressNotifier.value;
    progressNotifier.value = ProgressBarState(
        current: oldState.current, buffered: oldState.buffered, total: total);
    // R6: أي مسار بيعلن مدة لازم يطبّق استرجاع الموضع النسبي بعد تبديل
    // القارئ — قبل كده كان مربوط بمسار واحد بس فالمدة توصل من مسار تاني
    // والموضع يفضل صفر.
    if (total > Duration.zero) _applyPendingSeekRatio(total);
  }

  /// يحفظ موضع السورة الحالية كل خمس ثوانٍ على الأكثر (FR-18).
  void _saveCurrentPosition(Duration position) {
    final mediaItem = _audioHandler.mediaItem.value;
    if (mediaItem == null || position.inMilliseconds < 3000) return;
    final now = DateTime.now();
    if (now.difference(_lastPositionSave).inSeconds < 5) return;
    _lastPositionSave = now;
    // الإذاعة عنصر مش سورة: مفيش موضع يتحفظ لها.
    final surahId = _surahNumberOf(mediaItem);
    if (surahId == null) return;
    SharedPrefs.setSurahPosition(surahId, position.inMilliseconds);
    _saveLastSession(mediaItem, position);
  }

  /// يحفظ «إيه اللي كان بيتسمع وفين وقف» بعد إعادة الفتح (عيب ع٢).
  void _saveLastSession(MediaItem mediaItem, Duration position) {
    if (position.inMilliseconds < 3000) return;
    final surahId = _surahNumberOf(mediaItem);
    if (surahId == null) return;
    final total = progressNotifier.value.total;
    final session = LastSession(
      surahId: surahId,
      surahTitle: mediaItem.title,
      arabicTitle: mediaItem.extras?['arabicTitle'] as String? ?? '',
      positionMs: position.inMilliseconds,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      reciterId: currentRecitator.value.id,
      totalMs: total > Duration.zero ? total.inMilliseconds : null,
    );
    _lastSessionStore.save(session);
    resumeNotifier.value = session;
  }

  void _listenToChangesInSurah() {
    _audioHandler.mediaItem.listen((mediaItem) async {
      // R2 (١٢ ديسمبر ٢٠٢٦): «حذف الكل» كان بيرجّع اسم السورة للشريط بعد ما
      // يتمسح: removeAll بتفضي الطابور وتصفّر العنوان، بس mediaItem بيفضل
      // شايل العنصر القديم، والمستمع ده كان بيعيد كتابة العنوان منه. دلوقتي
      // المشغّل بيفضّي mediaItem مع المسح، وهنا بنمسح العناوين معاه.
      if (mediaItem == null) {
        currentSongTitleNotifier.value = '';
        currentSurahArabicTitleNotifier.value = '';
        currentMediaIdNotifier.value = '';
        return;
      }
      final surahId = _surahNumberOf(mediaItem);
      if (surahId != null &&
          currentSongTitleNotifier.value != mediaItem.title) {
        final recentlyPlayed = recentlyPlayedNotifier.value;

        // checks weither mediaItem is already in recently played list
        if (recentlyPlayed.any(
          (element) => element.id == surahId,
        )) {
          recentlyPlayed.removeWhere(
            (element) => element.id == surahId,
          );
        } else if (recentlyPlayed.length > 4) {
          recentlyPlayed.removeLast();
        }
        recentlyPlayed.insert(0, Surah.fromMediaItem(mediaItem));
        SharedPrefs.setRecentlyPlayed(recentlyPlayed);
        recentlyPlayedNotifier.value = recentlyPlayed.toList();
      }

      _completionHandledFor = null;
      // عيب D1 (١١ ديسمبر ٢٠٢٦): مدة السورة كانت بتفضل من اللي قبلها،
      // فالبقرة (٢:٠١:٠٤) تفضل ظاهرة بعد ما تفتح الفاتحة (٠:٤٦)، والسحب على
      // الشريط بالإجمالي الغلط كان بيقلب السورة ويوقف التشغيل (D2).
      // بنصفّر الشريط ونحط مدة العنصر الجديد (أو صفر لحد ما توصل من المشغّل).
      // D1: تصفير الشريط واختيار مدة المقطع بقوا في `_listenToTotalDuration`
      // (اللي بيسمع mediaItem قبلي هنا)، لأن التصفير هنا كان بيمسح المدة
      // اللي اتقبلت من العنصر نفسه على الويب.
      currentMediaIdNotifier.value = mediaItem.id;
      currentSongTitleNotifier.value = mediaItem.title;
      currentSurahArabicTitleNotifier.value =
          mediaItem.extras?["arabicTitle"] as String? ?? '';
      await _restoreSavedPosition(mediaItem);
      _updateSkipButtons();
    });
  }

  /// يستكمل من الموضع المحفوظ عند فتح السورة، ويبدأ من الأول لو كان الموضع
  /// قريبًا من النهاية أو أقل من ثلاث ثوانٍ (FR-18).
  /// آخر سورة اتظبط لها الموضع المحفوظ في الجلسة.
  String? _lastRestoredId;

  Future<void> _restoreSavedPosition(MediaItem? mediaItem) async {
    if (mediaItem == null) return;
    // عيب «سحب الشريط بيرجع لورا» (١٠ ديسمبر ٢٠٢٦): الدالة كانت بتشتغل مع كل
    // بثّ للعنصر — وتحديث المدة نفسه بثّ — فكانت بترجّع الموضع لآخر نقطة
    // محفوظة بعد أي سحب. بقت مرة واحدة لكل سورة فعلية.
    if (_lastRestoredId == mediaItem.id) return;
    _lastRestoredId = mediaItem.id;
    if (_skipRestoreForSurah == int.tryParse(mediaItem.id)) {
      _skipRestoreForSurah = null;
      return;
    }
    final surahId = _surahNumberOf(mediaItem);
    if (surahId == null) return;
    // التنقل بين السور يبدأ من ٠٠:٠٠ (أحمد، ١٢ ديسمبر ٢٠٢٦). الاستئناف من
    // موضع محفوظ للسورة اللي كانت شغالة بس؛ أي سورة تانية تتفتح من الأول،
    // وإلا الانتقال للسورة اللي بعدها كان بيروح لنقطة قديمة فيها.
    final lastSession = resumeNotifier.value;
    if (lastSession == null || lastSession.surahId != surahId) return;
    final saved = await SharedPrefs.getSurahPosition(surahId);
    if (saved < 3000) return;

    final total = progressNotifier.value.total;
    if (total.inMilliseconds > 0 && saved > total.inMilliseconds - 5000) {
      await SharedPrefs.clearSurahPosition(surahId);
      return;
    }
    await _audioHandler.seek(Duration(milliseconds: saved));
  }

  void _updateSkipButtons() {
    final mediaItem = _audioHandler.mediaItem.value;
    final playlist = _audioHandler.queue.value;
    if (playlist.length < 2 || mediaItem == null) {
      isFirstSongNotifier.value = true;
      isLastSongNotifier.value = true;
    } else {
      isFirstSongNotifier.value = playlist.first == mediaItem;
      isLastSongNotifier.value = playlist.last == mediaItem;
    }
  }

  // Events: Calls coming from the UI
  bool _initialized = false;

  void init() async {
    // FR-40: التهيئة تتم مرة واحدة حتى لو الشاشة اتبنت أكثر من مرة.
    if (_initialized) return;
    _initialized = true;
    _initDefaultRecitator();
    _initFavorites();
    _initRecentlyPlayed();
    // R6: لازم نستنى استرجاع الطابور قبل ما نحدد فهرس السورة المحفوظة،
    // وإلا الطابور لسه فاضي والفهرس يفضل صفر (والتظليل على الصف الأول).
    _initLastSession();
    _restoreQueueAndSession();
    _initAutoNext();
    _listenToChangesInPlaylist();
    _listenToPlaybackState();
    _listenToCurrentPosition();
    _listenToBufferedPosition();
    _listenToTotalDuration();
    _listenToChangesInSurah();
    _listenToPlaybackErrors();
    // قياس ٢٣ ديسمبر (فرع القياس فقط): RSS كل ٥ ثواني عشان نشوف النمو
    // لحظة بلحظة وأي حاجة بتكبر معاه.
    // مش في التستات: مؤقّت دوري بيفضل معلّق بعد ما الشجرة تتقفل.
    if (Platform.environment['FLUTTER_TEST'] != 'true') {
      Timer.periodic(const Duration(seconds: 5), (_) {
        // ignore: avoid_print
        print('rss_kb=${ProcessInfo.currentRss ~/ 1024} '
            'max_kb=${ProcessInfo.maxRss ~/ 1024}');
      });
    }
  }

  /// R2: فشل البثّ (شبكة/ملف تالف/timeout) من معالج الصوت بيوصل هنا، وبيتحوّل
  /// لرسالة عربية + «جرّب تاني» + إعادة محاولة تلقائية. قبل كده كان بيتبلع.
  void _listenToPlaybackErrors() {
    final handler = _audioHandler;
    if (handler is! PlaybackFailureSource) return;
    (handler as PlaybackFailureSource).playbackErrors.listen((error) {
      reportPlaybackFailure(error, retry: _retryCurrentSurah);
    });
  }

  /// إعادة تشغيل السورة اللي كانت شغالة (لزرار «جرّب تاني» ولإعادة المحاولة).
  Future<void> _retryCurrentSurah() async {
    final id = currentSurahId;
    if (id == null) return;
    Surah? surah;
    for (final candidate in _surahs) {
      if (candidate.id == id) {
        surah = candidate;
        break;
      }
    }
    if (surah == null) return;
    await playSurah(surah);
  }

  Future _initAutoNext() async {
    autoNextNotifier.value = await SharedPrefs.getAutoNext();
  }

  /// تشغيل/إيقاف متابعة السورة اللي بعدها، ويُحفظ الاختيار.
  void setAutoNext(bool value) {
    autoNextNotifier.value = value;
    SharedPrefs.setAutoNext(value);
  }

  Future playSurah(Surah surah) async {
    try {
      await _playSurahInner(surah);
      _clearAutoRetry();
    } catch (error) {
      // R2: بدل ما الضغطة تبلع بصمت، رسالة عربية + «جرّب تاني».
      reportPlaybackFailure(error, retry: () => playSurah(surah));
    }
  }

  Future<void> _playSurahInner(Surah surah) async {
    // R2-٣: الضغط على «آخر ما شغّلت» لسورة شغّالة دلوقتي كان بيعمل stop()
    // فالتلاوة توقف وترجع ٠:٠٠ والمشغّل المصغّر يفضل معلّق على سورة تانية.
    // لو هي هي، نكمّل تشغيل بس.
    final currentItem = _audioHandler.mediaItem.value;
    if (currentItem != null && _surahNumberOf(currentItem) == surah.id) {
      if (!_audioHandler.playbackState.value.playing) play();
      return;
    }
    // ١٩ ديسمبر ٢٠٢٦ (مقاس على المحاكي، رن 50532258886): `stop()` قبل
    // التبديل بيسيب حالة المشغّل `NONE`، و`play()` بعده ما رجّعهاش `PLAYING`
    // في ٢ من ٥ دوسات على «التالي». بنوقف بس لما يكون واقف أصلًا.
    final wasPlaying = _audioHandler.playbackState.value.playing;
    if (!wasPlaying) stop();
    // عنصر الإذاعة في القائمة مش سورة ومعرّفه مش رقم، فأي `int.parse` عليه
    // بيرمي استثناء ويوقف التشغيل. بنفضّي القائمة من العناصر اللي مش سور
    // الأول (عيب: «تشغيل سورة بعد إذاعة بيكسر التطبيق»).
    if (_audioHandler.queue.value.any((item) => _surahNumberOf(item) == null)) {
      await _audioHandler.customAction("removeAll");
    }
    bool inPlaylist = false;

    // checks if surah is already in playlist
    for (var mediaItem in playlist) {
      if (_surahNumberOf(mediaItem) == surah.id) {
        inPlaylist = true;
        break;
      }
    }

    if (inPlaylist) {
      // returns the item(Surah) that already is in the playlist
      final itemInPlaylist = playlist
          .firstWhere((mediaItem) => _surahNumberOf(mediaItem) == surah.id);

      // returns the index of the item in the playlist
      int indexOfSurah = _audioHandler.queue.value.indexOf(itemInPlaylist);

      // المسار المحلي بيتقرأ وقت التشغيل مش وقت الإضافة: لو السورة اتنزّلت
      // بعد ما دخلت القائمة، العنصر لسه شايل رابط الشبكة. بنحدّث رابطه قبل
      // التشغيل عشان يقرأ من الملف المنزّل (وإلا التنزيل ملوش لازمة).
      final freshUrl = await _urlFor(surah);
      if (itemInPlaylist.extras?['url'] != freshUrl) {
        final updated = itemInPlaylist.copyWith(
          extras: <String, dynamic>{
            ...?itemInPlaylist.extras,
            'url': freshUrl,
          },
        );
        await _audioHandler.removeQueueItemAt(indexOfSurah);
        await _audioHandler.insertQueueItem(indexOfSurah, updated);
      }
      _audioHandler.skipToQueueItem(indexOfSurah);
    } else {
      await add(surah, placeAtCurrentPosition: true);

      // R2: `playlist` هنا كانت لقطة قديمة (قبل `add`)، فطولها ١ دايمًا
      // والانتقال ما كانش بيتنفّذ: السورة تتضاف والطابور يبقى ٢ والمشغّل
      // يفضل على السورة القديمة. لازم نقرا الطابور بعد الإضافة.
      final q = _audioHandler.queue.value;
      if (q.length > 1) {
        await _switchTrack(forward: true, force: true);
      }
    }
    play();
    // تأكيد واحد: لو المشغّل كان شغال قبل الانتقال، لازم يفضل شغال. القياس
    // بيقول الحالة بتفضل `NONE` أحيانًا لو المصدر الجديد لسه بيجهز.
    if (wasPlaying) {
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        final state = _audioHandler.playbackState.value;
        if (!state.playing &&
            state.processingState == AudioProcessingState.idle &&
            currentSurahId == surah.id) {
          play();
        }
      });
    }
    _watchPlaybackStart(surah.id);
  }

  /// R5: أربعة عيوب (المتابعة، «التالي»، تغيير القارئ، فشل الستريم) شكلهم
  /// واحد: العنوان بيتغيّر، المدة ٠:٠٠، والصوت ما بيبدأش. الفشل بس لما يبقى
  /// **صفر تقدّم**، مش لما يعدّي وقت: البقرة ٥٨ ميجا على شبكة بطيئة بتاخد
  /// دقايق وهي شغالة طبيعي، ومهلة مطلقة كانت هتعلن فشل عليها وتعيد التحميل
  /// من الأول كل مرة.
  Timer? _startWatchdog;
  DateTime _lastProgressAt = DateTime.now();

  /// أي إشارة إن المصدر شغال (بافر اتقدّم، أو حالة loading/buffering).
  void _markPlaybackProgress() {
    _lastProgressAt = DateTime.now();
  }

  void _watchPlaybackStart(int surahId) {
    // المراقب بيشتغل بس لما يكون فيه واجهة بتسمع الفشل (main بيسجل مستمع).
    // من غير كده بيسيب مؤقّت شغال بلا فايدة — واختبارات الويدجت كانت بتفشل
    // بسبب مؤقّت سايب بعد ما الشجرة تتقفل.
    if (!playbackErrorNotifier.hasAnyListener) return;
    _startWatchdog?.cancel();
    _lastProgressAt = DateTime.now();
    _startWatchdog = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (currentSurahId != surahId) {
        timer.cancel();
        return;
      }
      // ١٧ ديسمبر ٢٠٢٦: كان هنا `if (total > 0) cancel` — يعني أول ما المدة
      // تتعرف المراقب بيقف، فالبَفَر الواقف بيفضل «شغال» للأبد. الوقفة بقت
      // في `StallDetector` (إشارة عرض بس، مش إيقاف تشغيل).
      final idle = DateTime.now().difference(_lastProgressAt);
      if (idle < const Duration(seconds: 10)) return;
      timer.cancel();
      reportPlaybackFailure(
        const ApiException(ApiErrorKind.network, 'المقطع ما اتحمّلش'),
        retry: _retryCurrentSurah,
      );
    });
  }

  /// رابط التلاوة: الملف المنزَّل لو موجود، وإلا الشبكة (ت٣).
  /// R2: أي نداء شبكة في مسار التشغيل لازم يكون له سقف زمني. من غير سقف،
  /// «التالي» على الويب كان بيفضل مستني رد api.quran.com للأبد: مفيش صوت
  /// جديد، مفيش رسالة، ولا حتى استثناء يتسجل.
  static const Duration _urlTimeout = Duration(seconds: 10);

  Future<String> _urlFor(Surah surah) async {
    return await _urlForInner(surah).timeout(_urlTimeout);
  }

  Future<String> _urlForInner(Surah surah) async {
    final reciterId = currentRecitator.value.id;
    if (getIt.isRegistered<DownloadManager>()) {
      final local =
          await getIt<DownloadManager>().localPathFor(surah.id, reciterId);
      if (local != null && local.isNotEmpty) return Uri.file(local).toString();
    }
    // من نفس مصدر التلاوة، حتى يعمل القرّاء الإضافيون (mp3quran) هنا أيضًا.
    if (getIt.isRegistered<TilawaSource>()) {
      return getIt<TilawaSource>()
          .urlFor(reciterId: reciterId, surahNumber: surah.id);
    }
    return getRecitionUrl(reciterId, surah.id);
  }

  void setQuranVolume(double volume) {
    _audioHandler.customAction("setVolume", {"volume": volume});
    quranVolume.value = volume;
  }

  /// يشغّل إذاعة مباشرة في نفس مشغّل التطبيق.
  ///
  /// نفس الجلسة (audio_service) معناها إن البثّ بيكمل في الخلفية وأزرار
  /// الإشعار بتشتغل زي التلاوة تمامًا. قبل التشغيل بنفضّي القائمة عشان
  /// الإذاعة ما تدخلش في «التالي/السابق» بتاعة السور.
  Future<void> playRadio(
      {required String title, required String url, int? id}) async {
    await _audioHandler.customAction("removeAll");
    await _audioHandler
        .customAction("playRadio", {"title": title, "url": url, "id": id});
  }

  /// رقم السورة من عنصر التشغيل، أو null لو العنصر مش سورة (زي الإذاعة).
  int? _surahNumberOf(MediaItem mediaItem) => int.tryParse(mediaItem.id);

  void play() {
    _audioHandler.play();
  }

  void pause() {
    _audioHandler.pause();
    // نحفظ الوقفة الحالية فورًا بدل ما نستنى دورة الحفظ الجاية (عيب ع٢).
    final mediaItem = _audioHandler.mediaItem.value;
    if (mediaItem != null) {
      _saveLastSession(mediaItem, progressNotifier.value.current);
    }
  }

  /// D2: السحب على الشريط بيتقيّد بمدة السورة الحقيقية.
  ///
  /// قبل كده لما `total` كان مدة سورة تانية، السحب لـ٦٠٪ كان بيطلب موضع أكبر
  /// من مدة السورة الحالية، فالمشغّل يخلّصها وينتقل للسورة اللي بعدها.
  Future<void> seek(Duration position) async {
    final total = progressNotifier.value.total;
    final target =
        clampSeekPosition(position, total > Duration.zero ? total : null);
    final oldState = progressNotifier.value;
    progressNotifier.value = ProgressBarState(
        current: target, buffered: oldState.buffered, total: oldState.total);
    await _audioHandler.seek(target);
  }

  /// R2-١/٢: حالة «بين سورتين». الواجهة بتوري مؤشر تحميل عليها، والضغط
  /// المتكرر أثناء التبديل بيتجاهل بدل ما يبعت طلبات متراكمة.
  final ValueNotifier<bool> isSwitchingTrack = ValueNotifier<bool>(false);

  Future<void> previous() async {
    try {
      await _previousInner();
    } catch (error) {
      reportPlaybackFailure(error, retry: previous);
    }
  }

  Future<void> _previousInner() async {
    if (isSwitchingTrack.value) return;
    if (_hasQueueNeighbour(forward: false)) {
      await _switchTrack(forward: false);
      return;
    }
    // نفس سلوك المشغّل الحالي: بعد أول ٣ ثوانٍ «السابق» بيرجّع لأول السورة،
    // وقبلها بيروح للسورة اللي قبلها.
    if (progressNotifier.value.current > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    await _playAdjacentSurah(forward: false);
  }

  Future<void> next() async {
    try {
      await _nextInner();
    } catch (error) {
      // R2: أي استثناء في الطريق (بناء الرابط، التبديل، الشبكة) بيوصل
      // للمستخدم كرسالة عربية + «جرّب تاني»، مش ضغطة ميتة.
      reportPlaybackFailure(error, retry: next);
    }
  }

  Future<void> _nextInner() async {
    // R2: مسارات «التالي» كانت بترجع بصمت. اللوج ده بيقول أي مسار اتنفّذ.
    if (isSwitchingTrack.value) {
      return;
    }
    final hasNeighbour = _hasQueueNeighbour(forward: true);
    if (hasNeighbour) {
      final before = currentSurahId;
      await _switchTrack(forward: true);
      if (await _trackChanged(from: before)) return;
      // R2: `skipToNext` رجع من غير ما يغيّر المقطع (بيحصل على الويب ولو
      // القائمة مش متزامنة). الزر كان يبان ميت وهو «نجح»، فبنكمّل من ترتيب
      // المصحف بدل ما نسكت.
    }
    await _playAdjacentSurah(forward: true);
  }

  /// بيتأكد إن المشغّل غيّر المقطع فعلًا بعد `skipToNext`.
  Future<bool> _trackChanged({required int? from}) async {
    for (var i = 0; i < 9; i++) {
      if (currentSurahId != from) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return currentSurahId != from;
  }

  bool _hasQueueNeighbour({required bool forward}) {
    final items = _audioHandler.queue.value;
    final current = _audioHandler.mediaItem.value;
    if (current == null) return false;
    final index = items.indexWhere((item) => item.id == current.id);
    if (index < 0) return false;
    return forward ? index + 1 < items.length : index > 0;
  }

  /// R2-١: زر «التالي» كان ميت تمامًا لما قائمة التشغيل فيها سورة واحدة
  /// (وده الوضع الطبيعي لما المستخدم يشغّل سورة من الرئيسية)، لأن المشغّل
  /// مالوش عنصر تالي فيرجع من غير ما يعمل حاجة. بنكمّل من ترتيب المصحف.
  Future<void> _playAdjacentSurah({required bool forward}) async {
    final currentId = currentSurahId;
    if (currentId == null) {
      return;
    }
    final target = currentId + (forward ? 1 : -1);
    if (target < 1 || target > 114) {
      // R2: «السابق» في أول سورة كان سكوت كامل. رسالة قصيرة بدل الضغطة الميتة.
      if (!forward) {
        userNoticeNotifier.value = null;
        userNoticeNotifier.value = 'إنت في أول سورة في المصحف';
      }
      return;
    }
    Surah? surah;
    for (final candidate in _surahs) {
      if (candidate.id == target) {
        surah = candidate;
        break;
      }
    }
    if (surah == null) {
      return;
    }
    isSwitchingTrack.value = true;
    try {
      // سورة جديدة تبدأ من الأول: مفيش استرجاع لموضع محفوظ قديم.
      _skipRestoreForSurah = target;
      await playSurah(surah);
    } finally {
      isSwitchingTrack.value = false;
    }
  }

  Future<void> _switchTrack({required bool forward, bool force = false}) async {
    // R2: `_playAdjacentSurah` بيقفل العلم قبل ما ينادي playSurah، فلما
    // playSurah يضيف السورة ويطلب الانتقال كان بيلاقي العلم مقفول ويرجع
    // بصمت — وده اللي كان بيخلي «التالي» يضيف السورة وما يشغّلهاش.
    if (!force && isSwitchingTrack.value) {
      return;
    }
    isSwitchingTrack.value = true;
    try {
      // مهلة: لو المشغّل ما ردّش، الزر ما يفضلش مقفول للأبد.
      await (forward
              ? _audioHandler.skipToNext()
              : _audioHandler.skipToPrevious())
          .timeout(const Duration(seconds: 8));
    } on TimeoutException {
      // التبديل اتأخر أكتر من اللازم: بنفكّ الزر بدل ما يعلّق.
    } catch (error) {
    } finally {
      isSwitchingTrack.value = false;
    }
  }

  /// R2-٦: بعد بناء القائمة على القارئ الجديد، المشغّل محتاج وقت يحمّل
  /// العنصر. طلب `seek` قبل كده بيتوه أثناء التحميل فالتلاوة تبدأ من الأول
  /// (٠.٤ ثانية في قياس R2). بنستنى حالة `ready` بعدين نرجّع الموضع.
  Future<void> _restoreAfterReload(Duration position, String itemId) async {
    if (position <= Duration.zero) return;
    try {
      await _audioHandler.playbackState
          .firstWhere((state) =>
              state.processingState == AudioProcessingState.ready &&
              _audioHandler.mediaItem.value?.id == itemId)
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      return; // ما وصلناش لحالة جاهزة: نبدأ من الأول بدل ما نعلّق.
    }
    await _audioHandler.seek(position);
  }

  /// مؤقّت النوم: إلغاء صريح (قرار أحمد ١١ ديسمبر ٢٠٢٦).
  void cancelSleepTimer() {
    _timer?.cancel();
    _timer = null;
    sleepTimer.value = 0;
    _audioHandler.customAction("setSleepTimer", {"minutes": 0});
  }

  void repeat() {
    final currentRepeatMode = repeatModeNotifier.value;
    switch (currentRepeatMode) {
      case RepeatModeState.none:
        repeatModeNotifier.value = RepeatModeState.all;
        _audioHandler.setRepeatMode(AudioServiceRepeatMode.all);
        break;
      case RepeatModeState.all:
        repeatModeNotifier.value = RepeatModeState.one;
        _audioHandler.setRepeatMode(AudioServiceRepeatMode.one);
        break;
      case RepeatModeState.one:
        repeatModeNotifier.value = RepeatModeState.none;
        _audioHandler.setRepeatMode(AudioServiceRepeatMode.none);
        break;
    }
  }

  void shuffle() {
    final enable = !isShuffleModeEnabledNotifier.value;
    isShuffleModeEnabledNotifier.value = enable;
    if (enable) {
      _audioHandler.setShuffleMode(AudioServiceShuffleMode.all);
    } else {
      _audioHandler.setShuffleMode(AudioServiceShuffleMode.none);
    }
  }

  /// adds new Surah to Playlist
  /// returns true if the surah was already in the playlist
  Future<bool> add(Surah surah,
      {bool placeAtCurrentPosition = false, int? index}) async {
    final url = await _urlFor(surah);
    final playlist = _audioHandler.queue.value;
    final MediaItem item = MediaItem(
        id: surah.id.toString().padLeft(3, "0"),
        album: reciterNameAr(currentRecitator.value.name),
        // الاسم العربي: الإشعار والودجت بيقروا `title`، واللاتيني كان بيطلع لهم.
        title: surah.arabicTitle.isEmpty ? surah.title : surah.arabicTitle,
        // ١٧ ديسمبر ٢٠٢٦: كان هنا `artUri` لصورة من Unsplash (رابط لموقع
        // تالت). اتشال بالكامل: أصل من برّه التطبيق ممنوع، ومستهلكه الوحيد
        // كان صورة الإشعار — والنص الأبيض كان بيغرق فوقها. من غير صورة
        // الإشعار بيرجع لسطح صلب والاسم يبان.
        extras: {"url": url, "arabicTitle": surah.arabicTitle});

    bool inPlaylist = false;

    // checks if surah is already in playlist
    for (var mediaItem in playlist) {
      if (_surahNumberOf(mediaItem) == surah.id) {
        inPlaylist = true;
        break;
      }
    }

    if (inPlaylist) return true;

    if (placeAtCurrentPosition) {
      MediaItem? current = _audioHandler.mediaItem.value;

      // checks if there is already a item playing (in the queue) or not
      if (current == null) {
        await _audioHandler.addQueueItem(item);
      } else {
        int currentIndex =
            _audioHandler.queue.value.indexOf(_audioHandler.mediaItem.value!);

        await _audioHandler.insertQueueItem(currentIndex + 1, item);
      }
    } else if (index == null || index < 0) {
      await _audioHandler.addQueueItem(item);
    } else {
      await _audioHandler.insertQueueItem(index, item);
    }
    return false;
  }

  /// Function to add chosen surahs (from choose mode) to playlist
  Future addChosenSurahs() async {
    for (final surah in choosedSurahs.value) {
      add(surah);
    }
  }

  Future<void> remove(Surah surah) async {
    final playlist = _audioHandler.queue.value;

    final matches =
        playlist.where((mediaItem) => _surahNumberOf(mediaItem) == surah.id);
    if (matches.isEmpty) return;
    final itemInPlaylist = matches.first;

    // returns the index of the item in the playlist
    int indexOfSurah = playlist.indexOf(itemInPlaylist);

    await _audioHandler.removeQueueItemAt(indexOfSurah);
  }

  /// Method to clear playlist
  Future removeAll() async {
    await _audioHandler.customAction("clear");
    currentSongTitleNotifier.value = "";
    playlistNotifier.value = [];
  }

  Future move(int oldIndex, int newIndex) async {
    if (oldIndex < newIndex) {
      newIndex--;
    }
    await _audioHandler
        .customAction("move", {"oldIndex": oldIndex, "newIndex": newIndex});
  }

  void dispose() {
    _trackDurationSub?.cancel();
    _audioHandler.customAction("dispose");
  }

  void stop() {
    _audioHandler.stop();
  }

  // GETTERS

  List<Surah> get surahs => _surahs;
  List<Recitator> get recitators => _recitators;
}

/// `hasListeners` محمي في `ChangeNotifier`، و`_watchPlaybackStart` محتاج يعرف
/// فيه واجهة بتسمع الفشل ولا لأ قبل ما يشغّل مؤقّت المراقبة.
class _PlaybackErrorNotifier extends ValueNotifier<ApiErrorKind?> {
  _PlaybackErrorNotifier(super.value);

  bool get hasAnyListener => hasListeners;
}

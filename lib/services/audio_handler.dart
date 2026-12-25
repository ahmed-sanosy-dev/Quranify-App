import 'dart:async';
import 'dart:developer' as developer;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_fi/consts/sounds.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/services/playback_state_throttle.dart';
import 'package:quran_fi/services/track_duration.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// معالج خدمة الصوت الوحيد في التطبيق.
///
/// عيب ع٣ (أحمد، ١.٠.٣): «أزرار الإشعار مش بتشتغل». `AudioService.init`
/// بيبني جلسة الوسائط في أندرويد ويربط أزرار الإشعار بالمعالج اللي بيرجّعه.
/// نداءه أكتر من مرة (بعد مهلة تهيئة أو إعادة محاولة) بيعمل جلسة تانية،
/// فأزرار الإشعار تفضل مربوطة بالمعالج القديم وهو ميت. هنا النداء مرة واحدة
/// والنتيجة محفوظة.
Future<AudioHandler>? _serviceHandler;

/// إعداد خدمة الصوت، وهو المصدر الوحيد لخصائص إشعار المشغّل.
///
/// عيب (أحمد، ١٢ ديسمبر ٢٠٢٦): «مقدرش أتحكم في المشغل من الإشعارات تشغيل
/// إيقاف تبديل». الأزرار نفسها كانت مسجّلة فعلًا (`notificationControls`
/// و`kCompactActionIndices`)، فالعيب في الإعداد مش في الأزرار. توثيق
/// `audio_service` بيقول بالحرف عن `androidStopForegroundOnPause`:
/// «Whether the Android service should switch to a lower priority state when
/// playback is paused ... while in this lower priority state, the operating
/// system will also be able to kill your service at any time to reclaim
/// resources».
///
/// يعني مع `true`: أول ما التلاوة تقف، الخدمة تنزل لأولوية واطية،
/// `AudioService.java:715-722` بينفّذ `stopForeground(STOP_FOREGROUND_DETACH)`
/// ويحرّر الـwakelock، وأندرويد حرّ يقتل الخدمة، فالإشعار يختفي بأزراره.
/// وده بالظبط اللي أحمد شافه: إشعار موجود وهو شغّال، ومفيش تحكم وهو واقف.
///
/// - `androidStopForegroundOnPause: false`: الخدمة تفضل في المقدمة وقت
///   الإيقاف، فالإشعار يفضل بأزراره.
/// - `androidNotificationOngoing: false`: مع الخدمة الأمامية العاملة،
///   `ongoing` بيتفرض من النظام أصلًا، فالقيمة دي مش بتضيف حماية، بس
///   بتخلّي النية واضحة: إشعار وسائط عادي مش إشعار مثبّت.
const AudioServiceConfig kAudioServiceConfig = AudioServiceConfig(
  // ١٧ ديسمبر ٢٠٢٦: كان `com.mycompany.myapp.audio` — اسم قناة من مشروع
  // تاني (نموذج audio_service). آمن يتغيّر دلوقتي لأن الإيميوليتور أثبت
  // إن مفيش أي NotificationChannel اتعملت للتطبيق أصلًا؛ لو كانت موجودة،
  // تغيير المعرّف بيعمل قناة جديدة ويسيب القديمة معلّقة.
  androidNotificationChannelId: 'com.tarteel.app.audio',
  androidNotificationChannelName: 'Quran',
  androidNotificationOngoing: false,
  androidStopForegroundOnPause: false,
  // ١٧ ديسمبر ٢٠٢٦: كان `ic_launcher_monochrome` — وده **طبقة `<monochrome>`
  // جوه adaptive icon**، مش أيقونة إشعار. مقاسها 432×432 والحبر في شريط
  // 264×82 بس (١٩٪ من الارتفاع)، فلما تتصغّر لـ24dp بتطلع شريحة مسطحة
  // (مقيسة على الجهاز: #E2E2E2 · ~٣٩×١٢ بكسل). `ic_stat_tarteel` أيقونة
  // إشعار حقيقية: هلال، شفافة، بهامش آمن 2dp من 24.
  androidNotificationIcon: 'drawable/ic_stat_tarteel',
  // ١٧ ديسمبر ٢٠٢٦: من غير اللون ده، أندرويد بياخد اللون الديناميكي من
  // خلفية الشاشة، فالكارت كان بيطلع برتقالي/خوخي مش أخضر ترتيل.
  notificationColor: TarteelTokens.notificationAccent,
);

/// [builder] للتشخيص والاختبار فقط: بيسمح بتثبيت الإعداد على منصة صوت
/// وهمية من غير بناء مشغّل حقيقي.
Future<AudioHandler> initAudioService({AudioHandler Function()? builder}) {
  return _serviceHandler ??= AudioService.init(
    builder: builder ?? () => MyAudioHandler(),
    config: kAudioServiceConfig,
  );
}

/// D2 (١١ ديسمبر ٢٠٢٦): السحب على شريط التقدّم كان بيغيّر السورة. لما
/// `total` يبقى مدة سورة تانية (عيب D1)، السحب لـ٦٠٪ بيطلب موضع أكبر من مدة
/// السورة الحالية، فالمشغّل يخلّصها وينتقل للي بعدها. هنا بنقيّد الموضع بمدة
/// السورة الحالية، وبنثبّت الطلب على عنصرها هي.
Duration clampSeekPosition(Duration position, Duration? duration) {
  if (duration == null || duration <= Duration.zero) return position;
  if (position < duration) return position;
  final last = duration - const Duration(milliseconds: 500);
  return last.isNegative ? Duration.zero : last;
}

/// أزرار الإشعار: سابق، تشغيل/إيقاف، تالي، وإغلاق.
///
/// `androidCompactActionIndices` لازم يشاور على ٣ أزرار موجودة فعلًا، وإلا
/// أندرويد بيرمي استثناء عند تحديث الإشعار ويفضل الشكل القديم بلا أزرار شغالة.
///
/// «التالي» و«السابق» بيظهروا بس لما يبقى فيه حاجة فعلًا في الاتجاه ده
/// (عيب ١٢ ديسمبر ٢٠٢٦: الجلسة كانت بتعلن `SKIP_TO_NEXT` والطابور فيه سورة
/// واحدة، فالزر كان بيبان ومش بيعمل حاجة).
List<MediaControl> notificationControls(
  bool playing, {
  bool hasNext = true,
  bool hasPrevious = true,
}) =>
    <MediaControl>[
      if (hasPrevious) MediaControl.skipToPrevious,
      playing ? MediaControl.pause : MediaControl.play,
      if (hasNext) MediaControl.skipToNext,
      // ١٧ ديسمبر ٢٠٢٦: `MediaControl.stop` اتشال. مش عشان أيقونته وحشة —
      // أيقونته مربع مصمت بالتصميم (اتقاس: ٨٤×٨٤، تغطية ٧٦٫٦٪)، وكان
      // بيبان كأنه زرار مكسور في صف الأزرار. إشعار الميديا في أندرويد
      // تلات كنترولات؛ والرابع بياكل خانة من العرض المضغوط ويقلّل مساحة
      // اللمس للتلاتة اللي المستخدم محتاجهم. «خلصت سماع» = وقّف أو اسحب
      // الإشعار، والاتنين موجودين.
    ];

const List<int> kCompactActionIndices = <int>[0, 1, 2];

/// الأزرار المضغوطة في الإشعار: أول ٣ أزرار موجودة، مش أكتر من طول القائمة.
///
/// `androidCompactActionIndices` بفهرس خارج المدى بيرمي استثناء عند تحديث
/// الإشعار ويفضل الشكل القديم بلا أزرار شغالة.
List<int> compactActionIndicesFor(int controlCount) =>
    <int>[for (var i = 0; i < (controlCount < 3 ? controlCount : 3); i++) i];

/// R2: أي معالج صوت بيبلّغ عن فشل البثّ من خلال الواجهة دي، والصفحة
/// الرئيسية بتحوّله لرسالة عربية + «جرّب تاني» (قاعدة واحدة لكل مسار فشل).
abstract class PlaybackFailureSource {
  Stream<Object> get playbackErrors;
}

/// العنصر الحالي من قائمة التشغيل وفهرس المشغّل.
///
/// العيب (١٢ ديسمبر ٢٠٢٦، «زر التنزيل مش موجود»): `mediaItem` كان بيتحط من
/// `currentIndexStream` بس. أول تشغيل بعد فتح التطبيق: حدث الفهرس بيوصل
/// قبل ما `sequenceStateStream` يملأ `queue`، فالشرط `playlist.isEmpty`
/// بيرجع و`mediaItem` يفضل `null` للأبد — والتلاوة شغالة والواجهة بتعرض
/// السورة. `PageManager.currentSurahId` بيقرا `mediaItem.id`، فكان `null`
/// وزر «تنزيل السورة» ما بيترسمش خالص.
///
/// الفهرس هنا فهرس في `queue` نفسها (نفس ترتيب `sequenceStateStream`)،
/// فالخلط مش محتاج تحويل: `shuffleIndices` بترتّب ترتيب التشغيل مش ترتيب
/// القائمة.
MediaItem? mediaItemAt(List<MediaItem> items, int? index) {
  if (items.isEmpty || index == null) return null;
  if (index < 0 || index >= items.length) return null;
  return items[index];
}

/// فهرس العنصر الحالي جوّه `queue`.
///
/// حقيقتان من just_audio 0.10.4 لازم يتفقوا:
/// - `queue` عندنا مبني من `sequenceState.effectiveSequence`
///   (`just_audio.dart:2172-2176`)، يعني **ترتيب التشغيل**: مخلوط لما الخلط
///   شغّال.
/// - `currentIndex` فهرس في **الترتيب الأصلي** (`just_audio.dart:550-552`).
///
/// فالتحويل لازم في كل قراءة لـ`queue`. من غيره، بعد الخلط `mediaItem` بيبقى
/// سورة تانية: العنوان بيتغيّر والمدة تبقى null فالشريط يقول ٠٠:٠٠–٠٠:٠٠
/// والصوت شغال (عيب أحمد، ١٢ ديسمبر ٢٠٢٦).
///
/// بترجّع null بدل فهرس خارج المدى، عشان مستمع just_audio ما يرميش استثناء.
/// عدد سور المصحف. معرّف عنصر السورة في المشغّل هو رقمها (`001`..`114`).
const int kSurahCount = 114;

/// هدف «التالي»/«السابق»: إما عنصر في الطابور، أو سورة من الكتالوج.
class SkipTarget {
  const SkipTarget.inQueue(this.playIndex) : surahId = null;
  const SkipTarget.inCatalog(this.surahId) : playIndex = null;

  /// مكانه في ترتيب التشغيل، لو موجود في الطابور.
  final int? playIndex;

  /// رقم السورة، لو الهدف من الكتالوج.
  final int? surahId;
}

/// مصدر الحقيقة الوحيد لسؤال «فيه تالي/سابق؟» — بيستخدمه **الاتنين**: تنفيذ
/// الأمر وإعلان الأزرار في الإشعار. لو اتحسبوا من مكانين مختلفين، الزر بيكذب
/// (عيب ١٢ ديسمبر ٢٠٢٦: الطابور عنصر واحد والجلسة بتعلن SKIP_TO_NEXT).
///
/// الهدف: العنصر اللي بعده في الطابور؛ ولو مفيش، السورة اللي بعدها في الكتالوج
/// (ما دام العنصر الحالي سورة ومعرّفه رقمها). آخر سورة = مفيش تالي، وأول
/// سورة = مفيش سابق.
SkipTarget? skipTargetFor({
  required List<MediaItem> queue,
  required int? playIndex,
  required bool forward,
}) {
  if (playIndex == null || playIndex < 0 || playIndex >= queue.length) {
    return null;
  }
  final nextPlay = forward ? playIndex + 1 : playIndex - 1;
  if (nextPlay >= 0 && nextPlay < queue.length) {
    return SkipTarget.inQueue(nextPlay);
  }
  final surah = int.tryParse(queue[playIndex].id);
  if (surah == null) return null;
  final target = forward ? surah + 1 : surah - 1;
  if (target < 1 || target > kSurahCount) return null;
  return SkipTarget.inCatalog(target);
}

/// يحوّل مكان العنصر في **ترتيب التشغيل** إلى فهرسه في **الترتيب الأصلي**.
///
/// `_player.seek(index:)` بياخد فهرس في الترتيب الأصلي (`currentIndex` نفسه)،
/// و`queue` عندنا في ترتيب التشغيل. فتمرير مكان التشغيل زي ما هو بيودّي
/// لسورة تانية لما الخلط شغّال (عيب «التالي بيروح لسورة غلط»، ١٢ ديسمبر ٢٠٢٦).
int? originalIndexFor({
  required int? playIndex,
  required bool shuffleModeEnabled,
  required List<int> shuffleIndices,
}) {
  if (playIndex == null || playIndex < 0) return null;
  if (!shuffleModeEnabled) return playIndex;
  if (playIndex >= shuffleIndices.length) return null;
  return shuffleIndices[playIndex];
}

int? playIndexFor({
  required int? currentIndex,
  required int queueLength,
  required bool shuffleModeEnabled,
  required List<int> shuffleIndices,
}) {
  if (currentIndex == null) return null;
  final index =
      shuffleModeEnabled ? shuffleIndices.indexOf(currentIndex) : currentIndex;
  if (index < 0 || index >= queueLength) return null;
  return index;
}

class MyAudioHandler extends BaseAudioHandler
    implements TrackDurationSource, PlaybackFailureSource, RecitationSpeedSink {
  final _player = AudioPlayer();
  final _soundPlayer = AudioPlayer();

  /// D1: مدة الملف الحقيقي من `durationStream` بتاع just_audio وحده.
  final StreamController<Duration?> _trackDurationController =
      StreamController<Duration?>.broadcast();

  @override
  Stream<Duration?> get trackDurationStream => _trackDurationController.stream;
  Timer? _sleepTimer;

  bool isSoundOn = false;

  /// سرعة التلاوة الحالية (١ = طبيعية).
  double _speed = 1;

  double get speed => _speed;

  /// يطبّق سرعة التلاوة على مشغّل التلاوة **وحده**.
  ///
  /// الأذان مش بيمر من هنا خلاص: صوته مورد إشعار مجدول، مفيش مشغّل في الطريق.
  /// وأصوات الطبيعة على `_soundPlayer` وبتفضل على سرعتها الطبيعية — سرعة
  /// ٠٫٧٥× لمطر هادي مش طلب حد، والمستخدم ما ياخدش باله إن الإعداد غيّرها.
  ///
  /// القيم غير الصالحة (٠ أو سالبة أو NaN) بتتجاهل: just_audio بيرمي عليها.
  @override
  Future<void> setSpeed(double speed) async {
    if (!speed.isFinite || speed <= 0) return;
    _speed = speed;
    await _player.setSpeed(speed);
  }

  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _noisySub;
  bool _resumeAfterInterruption = false;

  /// R2: أخطاء just_audio (شبكة، ملف تالف، timeout) كانت بتتبلع.
  final StreamController<Object> _playbackErrorController =
      StreamController<Object>.broadcast();

  @override
  Stream<Object> get playbackErrors => _playbackErrorController.stream;

  void _listenForPlaybackErrors() {
    _player.playbackEventStream.listen((_) {},
        onError: (Object error, StackTrace stack) =>
            _playbackErrorController.add(error));
    _player.playerStateStream.listen((_) {},
        onError: (Object error, StackTrace stack) =>
            _playbackErrorController.add(error));
    _player.errorStream
        .listen((PlayerException error) => _playbackErrorController.add(error));
  }

  MyAudioHandler() {
    unawaited(_configureAudioSession());
    _loadEmptyPlaylist();
    _listenForPlaybackErrors();
    _listenForSequenceStateChanges();
    _notifyAudioHandlerAboutPlaybackEvents();
    _listenForDurationChanges();
    _listenForCurrentSurahIndexChanges();
  }

  int getCurrentIndex() {
    return _player.currentIndex ?? 0;
  }

  /// جلسة الصوت: المقاطعات (مكالمة/إشعار) وفصل السماعة.
  ///
  /// عيب «المشغل بيتجمد» (أحمد، ١٠ ديسمبر ٢٠٢٦): مفيش أي تعامل مع مقاطعة
  /// صوت أو فصل سماعة. المكالمة كانت بتسيب المشغّل في حالة «شغّال» والصوت
  /// واقف، وأي ضغطة تشغيل بعدها ما بتعملش حاجة لأن الحالة متضاربة؛ وفصل
  /// السماعة كان بيخلّي التلاوة تنط على سماعة الجهاز في نص المجلس. هنا:
  /// وقفة عند بداية المقاطعة، ورجوع بعدها لو كنا بنشغّل، ووقفة عند فصل
  /// السماعة (`becomingNoisy`).
  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _noisySub = session.becomingNoisyEventStream.listen((_) {
        if (_player.playing) pause();
      });
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          _resumeAfterInterruption = _player.playing;
          if (_player.playing) pause();
          return;
        }
        if (event.type == AudioInterruptionType.pause ||
            event.type == AudioInterruptionType.unknown) {
          if (_resumeAfterInterruption) {
            _resumeAfterInterruption = false;
            play();
          }
        }
      });
    } catch (error) {
      developer.log('audio session: $error', name: 'tarteel.audio');
    }
  }

  Future<void> _loadEmptyPlaylist() async {
    try {
      await _player.setAudioSources([]);
    } catch (e) {
      if (kDebugMode) {
        print("Error: $e");
      }
    }
  }

  /// تقييد تحديثات الحالة (شوف `playback_state_throttle.dart`).
  final PlaybackStateThrottle _stateThrottle = PlaybackStateThrottle();

  void _notifyAudioHandlerAboutPlaybackEvents() {
    _player.playbackEventStream.listen((PlaybackEvent event) {
      final playing = _player.playing;
      // ~٣٠٠٠ حدث في الثانية على جهاز بطيء: بنبعت التغييرات الحقيقية بس،
      // والموضع لوحده بيتجمّع كل نص ثانية.
      if (!_stateThrottle.shouldPush(
        playing: playing,
        processing: _player.processingState,
        index: event.currentIndex,
        now: DateTime.now(),
      )) {
        return;
      }
      final controls = notificationControls(
        playing,
        hasNext: _canSkip(forward: true),
        hasPrevious: _canSkip(forward: false),
      );
      playbackState.add(playbackState.value.copyWith(
        controls: controls,
        shuffleMode: (_player.shuffleModeEnabled)
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        systemActions: const {
          MediaAction.seek,
        },
        // ٣ أزرار مضغوطة (سابق/تشغيل/تالي) — الفهرس ٤ (إغلاق) بيظهر في
        // القائمة الموسّعة بس، فما بيكسرش التحديث.
        androidCompactActionIndices: compactActionIndicesFor(controls.length),
        processingState: const {
          ProcessingState.idle: AudioProcessingState.idle,
          ProcessingState.loading: AudioProcessingState.loading,
          ProcessingState.buffering: AudioProcessingState.buffering,
          ProcessingState.ready: AudioProcessingState.ready,
          ProcessingState.completed: AudioProcessingState.completed,
        }[_player.processingState]!,
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        // speed: _player.speed,
        speed: _speed,
        queueIndex: event.currentIndex,
      ));
    });
  }

  void _listenForSequenceStateChanges() {
    _player.sequenceStateStream.listen((SequenceState? sequenceState) {
      final sequence = sequenceState?.effectiveSequence;
      if (sequence == null || sequence.isEmpty) return;
      final items = sequence.map((source) => source.tag as MediaItem);
      queue.add(items.toList());
      // R2: ممكن يكون حدث الفهرس وصل قبل القائمة، فبنزامن هنا كمان.
      _syncMediaItem();
    });
  }

  void _listenForDurationChanges() {
    _player.durationStream.listen((duration) {
      // D1: مدة `null` معناها «مش معروفة» (بتحصل لحظة تبديل السورة). قبل كده
      // كان `copyWith(duration: null)` بيتجاهل null، فالعنصر يفضل شايل مدة
      // السورة القديمة وتتعرض على الجديدة.
      if (duration == null || duration <= Duration.zero) return;
      _trackDurationController.add(duration);
      final newQueue = queue.value;
      final index = playIndexFor(
        currentIndex: _player.currentIndex,
        queueLength: newQueue.length,
        shuffleModeEnabled: _player.shuffleModeEnabled,
        shuffleIndices: _player.shuffleIndices,
      );
      if (index == null) return;
      final newMediaItem = newQueue[index].copyWith(duration: duration);
      newQueue[index] = newMediaItem;
      queue.add(newQueue);
      mediaItem.add(newMediaItem);
    });
  }

  /// يزامن `mediaItem` مع القائمة والفهرس الحاليين. بيتنادى من مستمع
  /// القائمة ومستمع الفهرس، فأي ترتيب وصول للأحداث بيسيب `mediaItem` صح.
  void _syncMediaItem() {
    final item = mediaItemAt(
      queue.value,
      playIndexFor(
        currentIndex: _player.currentIndex,
        queueLength: queue.value.length,
        shuffleModeEnabled: _player.shuffleModeEnabled,
        shuffleIndices: _player.shuffleIndices,
      ),
    );
    if (item == null) return;
    final current = mediaItem.value;
    if (current != null &&
        current.id == item.id &&
        current.extras?['url'] == item.extras?['url']) {
      return;
    }
    mediaItem.add(item);
  }

  /// فهرس المشغّل الحالي (تشخيص فقط، ١٢ ديسمبر ٢٠٢٦).
  int? get debugCurrentIndex => _player.currentIndex;

  /// يشغّل سورة برقمها من الكتالوج. بيركّبه `PageManager` (اللي عنده الكتالوج)،
  /// والمعالج بيستخدمه لما «التالي»/«السابق» يطلعوا بره الطابور.
  Future<bool> Function(int surahId)? playSurahById;

  UriAudioSource _createAudioSource(MediaItem mediaItem) {
    return AudioSource.uri(Uri.parse(mediaItem.extras!["url"] as String),
        tag: mediaItem);
  }

  void _listenForCurrentSurahIndexChanges() {
    _player.currentIndexStream.listen((index) async {
      if (index == null || queue.value.isEmpty) return;
      // D1: مع تبديل العنصر المدة القديمة بتبقى غير صالحة فورًا.
      _trackDurationController.add(null);
      _syncMediaItem();
    });
  }

  /// just_audio بيرمي `IllegalArgumentException` من `concatenatingInsertAll`
  /// لو المشغّل معندوش طابور متسلسل بعد (المصدر `null` أو عنصر مفرد).
  ///
  /// ده اللي كان بيحصل أول ما التطبيق يفتح ويشغّل آية: أول `addAudioSource`
  /// بيرمي `PlatformException(Error: java.lang.IllegalArgumentException)` من
  /// `method_channel_just_audio.dart:182`، والاستثناء يطلع غير ملتقط
  /// (مقيس على الجهاز: رن 51843282005، سطرين في اللوج في نفس الثانية) —
  /// فالطابور ما يتكبّش والتشغيل المتصل يفضل واقف والواجهة تقول «بيشغّل».
  ///
  /// الحل: نبني طابور متسلسل (فاضي، أو حامل للعنصر الحالي لو فيه) قبل أي إضافة.
  Future<void> _ensureConcatenatingQueue() async {
    final source = _player.audioSource;
    if (source is ConcatenatingAudioSource) return;
    await _player.setAudioSources(<AudioSource>[
      if (source != null) source,
    ]);
  }

  @override
  Future<void> addQueueItems(List<MediaItem> mediaItems) async {
    if (mediaItems.isEmpty) return;
    await _ensureConcatenatingQueue();
    final audioSources = mediaItems.map(_createAudioSource);
    await _player.addAudioSources(audioSources.toList());
  }

  @override
  Future<void> addQueueItem(MediaItem mediaItem) async {
    await _ensureConcatenatingQueue();
    await _player.addAudioSource(_createAudioSource(mediaItem));
  }

  @override
  Future<void> insertQueueItem(int index, MediaItem mediaItem) async {
    await _ensureConcatenatingQueue();
    // الفهرس ممكن ييجي من `queue.value` وهي مش متطابقة دايمًا مع طابور
    // المشغّل الفعلي (بعد `clearAudioSources` أو إضافة فشلت)، وفهرس أكبر من
    // الطول بيرمي نفس الاستثناء. بنحاصره في المدى الصح.
    final source = _player.audioSource;
    final size =
        source is ConcatenatingAudioSource ? source.children.length : 0;
    final safe = index < 0 ? 0 : (index > size ? size : index);
    await _player.insertAudioSource(safe, _createAudioSource(mediaItem));
  }

  @override
  Future<void> removeQueueItemAt(int index) async {
    _player.removeAudioSourceAt(index);
  }

  @override
  Future<void> updateQueue(List<MediaItem> queue) async {
    _player.clearAudioSources();
    await addQueueItems(queue);
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode shuffleMode) async {
    if (shuffleMode == AudioServiceShuffleMode.none) {
      _player.setShuffleModeEnabled(false);
    } else {
      await _player.shuffle();
      _player.setShuffleModeEnabled(true);
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    switch (repeatMode) {
      case AudioServiceRepeatMode.all:
        _player.setLoopMode(LoopMode.all);
        break;
      case AudioServiceRepeatMode.one:
        _player.setLoopMode(LoopMode.one);
        break;
      case AudioServiceRepeatMode.none:
        _player.setLoopMode(LoopMode.off);
        break;
      default:
        _player.setLoopMode(LoopMode.off);
        break;
    }
  }

  @override
  Future<void> skipToQueueItem(int index) async {
    if (index < 0 || index >= queue.value.length) return;
    // [index] مكان في ترتيب التشغيل (بيجي من `queue.indexOf`)، و`seek` بياخد
    // فهرس أصلي.
    final target = originalIndexFor(
      playIndex: index,
      shuffleModeEnabled: _player.shuffleModeEnabled,
      shuffleIndices: _player.shuffleIndices,
    );
    if (target == null) return;
    _player.seek(Duration.zero, index: target);
  }

  @override
  Future<void> play() async {
    // زر التشغيل في الإشعار بعد ما التطبيق يتقفل ويفتح: المشغّل ممكن يكون
    // بلا مصدر (اتفضّى)، فالتشغيل ما بيعملش حاجة. نعيد تحميل القائمة من
    // `queue` الأول (عيب ع٣).
    if (_player.audioSource == null && queue.value.isNotEmpty) {
      // نرجّع القائمة من نفس السورة اللي كانت بتتسمع، مش من أولها: الرجوع
      // لأول عنصر كان بيخلي زر التشغيل في الإشعار يبدأ سورة تانية تمامًا.
      final items = queue.value;
      final currentId = mediaItem.value?.id;
      final index = currentId == null
          ? 0
          : items.indexWhere((item) => item.id == currentId);
      try {
        await _player.setAudioSources(
          items.map(_createAudioSource).toList(),
          initialIndex: index < 0 ? 0 : index,
        );
      } catch (e) {
        if (kDebugMode) {
          print('Error restoring queue: $e');
        }
      }
    }
    _player.play();
    if (isSoundOn) {
      _soundPlayer.play();
    }
  }

  /// العنصر الحالي في القائمة (بيراعي الخلط لو مفعّل).
  int _currentQueueIndex(List<MediaItem> items) {
    final current = mediaItem.value;
    if (current == null) return -1;
    final direct = items.indexWhere((item) => item.id == current.id);
    if (direct >= 0) return direct;
    return playIndexFor(
          currentIndex: _player.currentIndex,
          queueLength: items.length,
          shuffleModeEnabled: _player.shuffleModeEnabled,
          shuffleIndices: _player.shuffleIndices,
        ) ??
        -1;
  }

  /// فيه تالي/سابق؟ نفس الدالة اللي بتنفّذ (`skipTargetFor`) — مصدر واحد.
  bool _canSkip({required bool forward}) =>
      skipTargetFor(
        queue: queue.value,
        playIndex: _currentQueueIndex(queue.value),
        forward: forward,
      ) !=
      null;

  /// «التالي» بيتنقل بمؤشر القائمة نفسه (R2-١). `seekToNext` بتاعة just_audio
  /// كانت بترجع من غير ما تعمل حاجة في بعض الحالات (مصدر واحد أو قائمة
  /// مبنية بالتدريج)، فالتلاوة القديمة كانت تفضل شغالة ثواني.
  ///
  /// «التالي» وهو واقف بادئ التشغيل، وده مقصود زي كل مشغلات أندرويد. التحقق
  /// منه على الجهاز (Maestro)، مش باختبار وحدة: السلوك جوّه just_audio الحقيقي
  /// ومفيش seam ليه.
  @override
  Future<void> skipToNext() async {
    final items = queue.value;
    if (items.isEmpty) return;
    final skip = skipTargetFor(
      queue: items,
      playIndex: _currentQueueIndex(items),
      forward: true,
    );
    if (skip == null) return;
    final catalogId = skip.surahId;
    if (catalogId != null) {
      // مش في الطابور: نفس المسار اللي بيختار بيه المستخدم سورة من القايمة.
      await playSurahById?.call(catalogId);
      return;
    }
    final target = originalIndexFor(
      playIndex: skip.playIndex,
      shuffleModeEnabled: _player.shuffleModeEnabled,
      shuffleIndices: _player.shuffleIndices,
    );
    if (target == null) return;
    await _player.seek(Duration.zero, index: target);
    await _player.play();
  }

  /// «السابق» (R2-٢): جوّه السورة يرجّع لأولها، وفي أولها يروح للسورة اللي
  /// قبلها — زي أي مشغّل.
  @override
  Future<void> skipToPrevious() async {
    final items = queue.value;
    if (items.isEmpty) return;
    final index = _currentQueueIndex(items);
    if (index < 0) return;
    if (_player.position > const Duration(seconds: 3)) {
      await _player.seek(Duration.zero);
      return;
    }
    if (index == 0) {
      final skip = skipTargetFor(
        queue: items,
        playIndex: index,
        forward: false,
      );
      final catalogId = skip?.surahId;
      if (catalogId != null) {
        await playSurahById?.call(catalogId);
        return;
      }
      await _player.seek(Duration.zero);
      return;
    }
    final target = originalIndexFor(
      playIndex: index - 1,
      shuffleModeEnabled: _player.shuffleModeEnabled,
      shuffleIndices: _player.shuffleIndices,
    );
    if (target == null) return;
    await _player.seek(Duration.zero, index: target);
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _player.pause();
    _soundPlayer.pause();
  }

  @override
  Future<void> stop() async {
    await _player.pause();
    await _player.stop();
    return super.stop();
  }

  @override
  Future<void> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (name == 'dispose') {
      await _interruptionSub?.cancel();
      await _noisySub?.cancel();
      await _player.dispose();
      await _soundPlayer.dispose();
      super.stop();
    } else if (name == "removeAll") {
      // manage Just Audio
      _player.clearAudioSources();
      queue.value = [];
    } else if (name == "setVolume") {
      await _player.setVolume(extras!["volume"]);
    } else if (name == "setSoundIndex") {
      _soundPlayer.pause();

      if (extras!["index"] != 0) {
        await _soundPlayer.setAudioSource(AudioSource.asset(
            "assets/audio/${sounds.keys.elementAt(extras["index"])}.mp3"));
        _soundPlayer.play();

        await _soundPlayer.setLoopMode(LoopMode.one);

        isSoundOn = true;
      } else {
        isSoundOn = false;
      }
    } else if (name == "setSoundVolume") {
      _soundPlayer.setVolume(extras!["volume"]);
    } else if (name == "clear") {
      _player.clearAudioSources();
      queue.value.clear();
      // R2: مفيش عنصر حالي بعد المسح. من غير السطر ده mediaItem بيفضل شايل
      // السورة القديمة، وأي مستمع بيقرا منها بيرجّع الشريط بعد «حذف الكل».
      mediaItem.add(null);
    } else if (name == "move") {
      if (extras != null &&
          extras.containsKey("oldIndex") &&
          extras.containsKey("newIndex")) {
        // moves AudioSource from oldIndex to NewIndex
        _player.moveAudioSource(extras["oldIndex"], extras["newIndex"]);
      }
    } else if (name == "playRadio") {
      // إذاعة مباشرة في نفس الجلسة: بثّ واحد بلا قائمة، والإشعار بياخد اسم
      // الإذاعة. البثّ مالوش مدة، فالشريط بيفضل عند الصفر (سلوك متوقع).
      final url = extras?["url"] as String?;
      final title = extras?["title"] as String? ?? '';
      if (url == null || url.isEmpty) return;
      final stationId = extras?["id"];
      final item = MediaItem(
        id: stationId == null ? 'radio:$title' : 'radio:$stationId',
        title: title,
        album: 'إذاعة القرآن الكريم',
        artist: 'بث مباشر',
        extras: {"url": url, "isRadio": true, "arabicTitle": ""},
      );
      await _player.setAudioSources([
        AudioSource.uri(Uri.parse(url), tag: item),
      ]);
      await _player.play();
    } else if (name == "setSleepTimer") {
      _sleepTimer?.cancel();
      if (extras != null &&
          extras.containsKey("minutes") &&
          extras["minutes"] > 0) {
        _sleepTimer = Timer(
          Duration(minutes: extras["minutes"]),
          () {
            // FR-23: المؤقت يوقف التلاوة وصوت الطبيعة معًا.
            pause();
            _soundPlayer.pause();
            isSoundOn = false;
          },
        );
      }
    }
  }

  /// خطوة التقديم/الإرجاع في الشريط: ١٠ ثوانٍ، نفس القيمة الافتراضية لـ
  /// `AudioServiceConfig.fastForwardInterval`/`rewindInterval`.
  ///
  /// الجلسة بتعلن `REWIND` و`FAST_FORWARD` دايمًا (`AUTO_ENABLED_ACTIONS` في
  /// `audio_service`)، وكانت الأوامر دي بتوصل للافتراضي اللي ما بيعملش حاجة:
  /// أمر معلن ومش منفّذ، وده نفس عيلة عيب أزرار الإشعار.
  static const Duration skipStep = Duration(seconds: 10);

  @override
  Future<void> fastForward() =>
      seek(clampSeekPosition(_player.position + skipStep, _player.duration));

  @override
  Future<void> rewind() {
    final target = _player.position - skipStep;
    return seek(target.isNegative ? Duration.zero : target);
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  /* GETTER */
  int get queueLength => queue.value.length;
  int get currentPlaylistIndex =>
      _player.currentIndex ?? queue.value.length - 1;
}

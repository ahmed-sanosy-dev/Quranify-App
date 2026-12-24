import 'package:quran_fi/services/shared_prefs.dart';
import 'package:audio_service/audio_service.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:quran_fi/pages/verse_actions_sheet.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/components/connection_stalled_notice.dart';
import 'package:quran_fi/components/mushaf_page_text.dart';
import 'package:quran_fi/components/reading_player_card.dart';
import 'package:quran_fi/components/verse_options_card.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/pages/translation_verse_page.dart';
import 'package:quran_fi/consts/recitations.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/diagnostics.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/mushaf_position.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:share_plus/share_plus.dart';

/// المصحف بالصفحات: ٦٠٤ صفحة، قلب بالصفحة، وقفز بالصفحة أو بالجزء.
///
/// التقسيم يأتي من `assets/quran/divisions.json` (انظر `MushafPages`)، فحدود
/// الصفحات ليست اجتهادًا: كل صفحة تبدأ من الآية المسجّلة لها في الأصل.
/// عدّادات بناء للاختبار فقط (١٧ ديسمبر ٢٠٢٦).
///
/// الغرض: إثبات إن تغيير الكلمة بيعيد بناء **الآية** مش **الصفحة**. الرقمين
/// مطلوبين مع بعض: «الآية اتبنت» لوحدها مش دليل، و«الصفحة اتبنت صفر» لوحدها
/// ممكن تكون الصفحة مش بتتبني أصلًا.
@visibleForTesting
int debugMushafShellBuilds = 0;

@visibleForTesting
int debugMushafPageViewBuilds = 0;

class MushafPagesPage extends StatefulWidget {
  const MushafPagesPage({
    super.key,
    required this.mushaf,
    this.pages,
    this.initialPage,
  });

  final QuranMushaf mushaf;

  /// تقسيم جاهز (للاختبارات)، وإلا يُحمَّل من الأصل.
  final MushafPages? pages;

  /// صفحة مبدئية صريحة (الختمة مثلًا). لو null نفتح آخر صفحة وقف عليها
  /// المستخدم — عيب R1-١ كان إن الشاشة تفتح صفحة ١ دايمًا.
  final int? initialPage;

  /// آخر حالة اتبنت — منفذ للاختبار بس (١٧ ديسمبر ٢٠٢٦).
  ///
  /// نوعه خاص عن قصد: التست بيوصله بالاستنتاج ويستخدم
  /// `debugSetPlayingWord`، مش بيسمّي النوع.
  @visibleForTesting
  static State<MushafPagesPage>? debugState;

  @override
  State<MushafPagesPage> createState() => _MushafPagesPageState();
}

class _MushafPagesPageState extends State<MushafPagesPage> {
  late PageController _controller;

  MushafPages? _pages;
  Object? _error;
  int _current = 1;
  double _scale = 1;
  bool _bookmarked = false;

  /// الختمة بتتقدم من الصفحة اللي المستخدم وقف عليها فعلًا (٥ ثوانٍ).
  Timer? _dwellTimer;

  static const Duration kDwell = Duration(seconds: 5);

  @override
  /// بيحاكي وصول كلمة جديدة من المشغّل، بنفس المسار اللي `_onWordChanged`
  /// بيمشيه — عشان التست يقيس الكود الحقيقي مش نسخة منه.
  @visibleForTesting
  void debugSetPlayingWord(int? word) {
    _playingWord.value = word;
  }

  /// بيحاكي `_onAyahChanged` — نفس اللي بيحصل لما المشغّل يعلن آية جديدة.
  @visibleForTesting
  void debugSetPlayingVerse(({int surah, int ayah})? verse) {
    setState(() {
      _playingVerse = verse;
      if (verse == null) _playingWord.value = null;
    });
  }

  @override
  void initState() {
    super.initState();
    MushafPagesPage.debugState = this;
    _current = widget.initialPage ?? 1;
    _controller = PageController(initialPage: _current - 1);
    _startDwell(_current);
    if (widget.pages != null) {
      _pages = widget.pages;
    } else {
      _load();
    }
    _restore();
    _loadReadingMode();
    // مصدر واحد للآية الحالية: الصفحة بتشترك في المشغّل المشترك من أول
    // ما تفتح، مش بس لما التشغيل يبدأ منها. من غير السطر ده، التشغيل من
    // القشرة بيسيب الكارت مخفي لأن المستمعين ما اتوصلوش أصلًا.
    // مشغّل الصوت مش مسجّل في تستات الويدجت اللي بتبني الصفحة لوحدها،
    // وفي التطبيق الحقيقي مسجّل دايمًا (service_locator).
    if (getIt.isRegistered<VersePlayerService>()) _ensureVersePlayer();
    _listenContinuous();
  }

  /// وضع كلمة-كلمة من الإعدادات (بيتقري مرة عند الفتح).
  Future<void> _loadReadingMode() async {
    final wordByWord = await _readingSettings.wordByWordEnabled();
    final versePlayback = await _readingSettings.versePlaybackEnabled();
    final style = await _readingSettings.highlightStyle();
    final reciterId = await SharedPrefs.getDefaultRecitator() ?? 7;
    final reciter = recitations.firstWhere(
      (item) => item['id'] == reciterId,
      orElse: () => recitations.first,
    );
    if (!mounted) return;
    setState(() {
      _wordByWord = wordByWord;
      _versePlayback = versePlayback;
      _highlightStyle = style;
      _reciterName = reciterNameAr(reciter['reciter_name'] as String);
    });
  }

  /// حالة التشغيل من المعالج: البطاقة بتتغيّر بين شغّال وموقوف.
  void _listenPlayback() {
    _playbackSub ??= getIt<AudioHandler>().playbackState.listen((state) {
      if (!mounted) return;
      if (state.playing == _playing) return;
      setState(() => _playing = state.playing);
    });
  }

  // ٢٢ ديسمبر ٢٠٢٦: كان هنا `_onProgress` بينادي `setState` على الصفحة كلها
  // لكل تغيّر ≥٠٫٠١ في التقدّم، والموضع بيتبعت كل ٢٠٠ms طول التشغيل. الكارت
  // هو الوحيد اللي بيقرا التقدّم، فبقى يسمع `progress` بنفسه
  // (`progressListenable`) والصفحة ما بتبنيش خالص لنبضة تقدّم.

  /// عدد آيات السورة من بيانات السورة (مش من نص ولا من رقم ثابت).
  int _ayahCountOf(int surah) {
    final data = widget.pages?.mushaf.surah(surah);
    return data?.ayahCount ?? 0;
  }

  /// الآية السابقة/التالية جوه السورة.
  void _stepVerse(int delta) {
    final current = _playingVerse;
    if (current == null) return;
    final target = current.ayah + delta;
    final total = _ayahCountOf(current.surah);
    if (target < 1 || (total > 0 && target > total)) return;
    _playAyah(current.surah, target);
  }

  /// التبديل بين عرض الصفحات وعرض نص السورة.
  ///
  /// **قرار الأب (٢٤ ديسمبر ٢٠٢٦):** «عرض المصحف بصفحات جانب النص القرآني»
  /// — الصفحات عرض، والنص القرآني عرض تاني جنبه، والتبديل من رأس الصفحة.
  /// قبل كده `MushafSurahPage` كانت مكتوبة وبتشتغل في الاختبارات بس **مفيش
  /// مسار تنقل بيوصلها**، فكانت شاشة ميتة وكل صور سطح القراءة كانت ليها.
  void _openSurahText() {
    final pages = _pages;
    if (pages == null) return;
    final page = pages.page(_current);
    if (page.verses.isEmpty) return;
    final first = page.verses.first;
    final surah = widget.mushaf.surah(first.surah);
    if (surah == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MushafSurahPage(
        mushaf: widget.mushaf,
        surah: surah,
        focusAyah: first.ayah,
        pages: pages,
      ),
    ));
  }

  /// مدخل التلاوة من رأس الصفحة: يبدأ تلاوة السورة لو مفيش تشغيل،
  /// وإلا يوقف/يستكمل. قبل كده مكنش فيه أي مدخل غير دوسة آية.
  Future<void> _togglePlaybackFromHeader() async {
    if (!getIt.isRegistered<PageManager>()) return;
    final pageManager = getIt<PageManager>();
    if (pageManager.currentSurahId == null) {
      final page = _pages?.page(_current);
      final first = (page != null && page.verses.isNotEmpty)
          ? page.verses.first.surah
          : null;
      if (first != null) await pageManager.playSurahById(first);
      return;
    }
    await _togglePlayPause();
  }

  Future<void> _togglePlayPause() async {
    final handler = getIt<AudioHandler>();
    if (_playing) {
      await handler.pause();
    } else {
      handler.play();
    }
  }

  int get _totalPages => widget.pages?.pages.length ?? 604;

  VersePlayer? _versePlayer;

  /// الآية اللي بتتقرا دلوقتي: بتعلَّم في الصفحة وبتتابع لو المستخدم قلّب.
  ({int surah, int ayah})? _playingVerse;

  /// الكلمة اللي بتتقرا دلوقتي في وضع كلمة-كلمة (١ = أول كلمة).
  ///
  /// ١٧ ديسمبر ٢٠٢٦: كانت `int?` مع `setState` على مستوى الصفحة، فكل كلمة
  /// كانت بتعيد بناء صفحة المصحف كلها. بقت `ValueNotifier` و`_verseText`
  /// بيلف الآية المعلَّمة بس في `ValueListenableBuilder` — **الآية تفضل
  /// `Text.rich` واحدة**، اللي بيتغيّر هو مين بيتبني مش النص.
  final ValueNotifier<int?> _playingWord = ValueNotifier<int?>(null);

  /// حالة المشغّل داخل الصفحة (§١٩٫٤).
  bool _playing = false;

  /// الفاصل بين آخر نص وكارت المشغّل العائم.
  ///
  /// مقيس: منطقة النص بتنتهي عند ٧٧٤ على شاشة ٨٤٤ (سطر «صفحة/جزء» تحتها)،
  /// والكارت بيبدأ عند ٦٨٦ ⇒ المساحة المطلوبة ٨٨dp = ٦٢ (الكارت) + ٢٦.
  /// ٤٠ بتدي ١٠٢، يعني ١٤dp فاصل زيادة — والتست بيثبت إن النص فوق الكارت.
  static const double _cardGap = 40;

  /// رقم السورة اللي المشغّل الرئيسي شغّال عليها، أو null.
  int? _continuousSurahId() {
    if (!getIt.isRegistered<PageManager>()) return null;
    return getIt<PageManager>().currentSurahId;
  }

  /// تقدّم السورة المتصلة كإشارة للكارت — **من غير** `setState` على الصفحة.
  ///
  /// ٢٢ ديسمبر ٢٠٢٦: القياس على الجهاز (`mushaf_shell_builds`) طلع ٨٣٥ إعادة
  /// بناء للصفحة في نافذة دوسة واحدة (~٤٢/ثانية). بعد ما التقدّم والتكرار
  /// انتقلوا للكارت (الآية-آية) نزل لـ٦٨١ — يعني كان فاضل مصدر تاني بيبني
  /// الصفحة كلها: المستمع ده. دلوقتي بيحدّث إشارة بس.
  final ValueNotifier<double> _surahProgressSignal = ValueNotifier<double>(0);

  void _onSurahProgress() {
    if (!mounted || !getIt.isRegistered<PageManager>()) return;
    final state = getIt<PageManager>().progressNotifier.value;
    final total = state.total.inMilliseconds;
    final value = total <= 0
        ? 0.0
        : (state.current.inMilliseconds / total).clamp(0.0, 1.0).toDouble();
    if ((value - _surahProgressSignal.value).abs() < 0.005) return;
    _surahProgressSignal.value = value;
  }

  /// بيتابع مشغّل السورة: العنصر اللي شغّال + تقدّمه.
  void _listenContinuous() {
    if (!getIt.isRegistered<PageManager>()) return;
    final pm = getIt<PageManager>();
    pm.progressNotifier.addListener(_onSurahProgress);
    _surahSub ??= getIt<AudioHandler>().mediaItem.listen((item) {
      if (!mounted) return;
      // ٢٢ ديسمبر ٢٠٢٦ — القياس: الصفحة كانت بتتبني **٦٫٦ مرة لكل نبضة موضع**
      // (٧٦٧ بناء / ١١٧ نبضة في ~٢٣ ثانية). السبب هنا: `mediaItem` بيتبعت
      // كتير أثناء التشغيل (كل تحديث حالة)، والكود كان بيعمل `setState` على
      // **كل** إرسال حتى لو العنصر نفسه ما اتغيّرش. بقى بيعيد الرسم لما
      // المعرّف يتغيّر بس.
      final id = item?.id;
      if (id == _lastMediaItemId) return;
      _lastMediaItemId = id;
      setState(() {});
    });
  }

  StreamSubscription<MediaItem?>? _surahSub;
  String? _lastMediaItemId;
  String _reciterName = '';
  StreamSubscription<PlaybackState>? _playbackSub;

  /// إعدادات القراءة: وضع كلمة-كلمة بيتقري مرة عند فتح الصفحة.
  final ReadingSettings _readingSettings = const ReadingSettings();
  bool _wordByWord = true;

  /// «تشغيل آية آية» من الإعدادات.
  ///
  /// ٢٠ ديسمبر ٢٠٢٦: المفتاح كان بيظهر في الإعدادات ومش بيتقري في سطح
  /// القراءة خالص (كان `mushaf_surah_page` القديم بس هو اللي بيقراه)، فكان
  /// مفتاح بلا أثر. دلوقتي بيفرق: مفعّل ⇒ التشغيل بيقف عند آخر آية في
  /// الصفحة (آية آية)، مقفول ⇒ بيكمّل لآخر السورة (تلاوة متصلة).
  bool _versePlayback = true;


  VerseHighlightStyle _highlightStyle = VerseHighlightStyle.color;

  VersePlayer _ensureVersePlayer() {
    final player = getIt<VersePlayerService>().player;
    player.wordByWord = _wordByWord;
    if (_versePlayer == null) {
      player.currentAyah.addListener(_onAyahChanged);
      player.currentWord.addListener(_onWordChanged);
      _listenPlayback();
      _versePlayer = player;
    }
    return player;
  }

  /// الكلمة اللي بتتقرا: بتتعلَّم لوحدها جوه الآية المعلَّمة.
  void _onWordChanged() {
    final word = _versePlayer?.currentWord.value;
    if (!mounted) return;
    // مفيش setState: اللي بيعيد الرسم هو الـValueListenableBuilder في
    // `_verseText`، مش الصفحة.
    _playingWord.value = word;
  }

  void _onAyahChanged() {
    final ayah = _versePlayer?.currentAyah.value;
    final surah = _versePlayer?.currentSurah;
    if (!mounted) return;
    setState(() {
      _playingVerse =
          (ayah == null || surah == null) ? null : (surah: surah, ayah: ayah);
      if (_playingVerse == null) _playingWord.value = null;
    });
    if (_playingVerse != null) _revealVerse(_playingVerse!);
  }

  /// يقلّب على صفحة الآية اللي بتتقرا (المتابعة).
  void _revealVerse(({int surah, int ayah}) verse) {
    final target = widget.pages?.pageOfVerse(verse.surah, verse.ayah);
    if (target == null || target == _current) return;
    if (target >= 1 && target <= _totalPages) {
      _goTo(target);
    }
  }

  /// «جرّب تاني» من سطر الوقفة: بيعيد تشغيل نفس الآية في وضع الآية-آية،
  /// أو بيكمّل من نفس الموضع في التلاوة المتصلة. **مش بيوقف حاجة.**
  void _retryStalled() {
    final verse = _playingVerse;
    if (verse != null) {
      unawaited(_playAyah(verse.surah, verse.ayah));
      return;
    }
    if (getIt.isRegistered<PageManager>()) getIt<PageManager>().play();
  }

  Future<void> _playAyah(int surah, int ayah) async {
    final player = _ensureVersePlayer();
    final page = widget.pages?.pageOfVerse(surah, ayah);
    var pageLast = ayah;
    if (page != null) {
      for (final data in widget.pages!.pages) {
        if (data.index == page && data.verses.isNotEmpty) {
          pageLast = data.verses.last.ayah;
          break;
        }
      }
    }
    final lastAyah = lastAyahForVersePlayback(
      versePlayback: _versePlayback,
      pageLastAyah: pageLast,
      surahAyahCount: _ayahCountOf(surah),
    );
    final ok = await player.playFrom(
      surah: surah,
      ayah: ayah,
      lastAyah: lastAyah,
      surahName: _surahNameOf(surah),
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('الآية دي مش متاحة للقارئ ده، جرّب قارئ تاني من الإعدادات'),
        duration: Duration(seconds: 3),
      ));
    }
  }

  String _surahNameOf(int surah) {
    final list = widget.mushaf.surahs;
    for (final item in list) {
      if (item.index == surah) return item.name;
    }
    return 'سورة ${arabicDigits(surah)}';
  }

  /// الدوس على آية في الصفحة يفتح خياراتها (تشغيل · تفسير · نسخ · مشاركة · حفظ).
  /// خيارات الآية: بطاقة مثبّتة تحت الآية الملموسة، مش bottom sheet (§١٩٫٥).
  Future<void> _openVerseActions(QuranVerse verse, Rect? anchor) async {
    final option = await showVerseOptionsCard(context, anchor: anchor);
    if (!mounted || option == null) return;
    final surahName = _surahNameOf(verse.surah);
    switch (option) {
      case VerseOption.play:
        await _playAyah(verse.surah, verse.ayah);
      case VerseOption.tafsir:
        openVerseTafsirSheet(context, verse: verse, mushaf: widget.mushaf);
      case VerseOption.copy:
        await copyVerseToClipboard(context, verse: verse, surahName: surahName);
      case VerseOption.share:
        // «مشاركة» بتفتح اختيار نص/صورة في نفس لغة البطاقة.
        final choice = await showVerseShareChoiceCard(context, anchor: anchor);
        if (!mounted || choice == null) return;
        if (choice == VerseShareChoice.text) {
          await shareVerseText(verse: verse, surahName: surahName);
        } else {
          // الترجمة المختارة بتيجي من الحزمة المضمّنة (مش شبكة)، ولو مش
          // متاحة بنشارك الآية لوحدها — الصورة ما تفشلش عشان ترجمة.
          String? translated;
          try {
            final key = await selectedTranslationKey();
            final bundled =
                await TranslationSource().verse(key, verse.surah, verse.ayah);
            translated = bundled?.text;
            // الحواشي مش بتتحط على الصورة (قرار ٢٤ ديسمبر ٢٠٢٦): الصورة
            // بتوصل لحد غريب، وأرقام الحواشي بين قوسين بتتقرا كغلطة. الحواشي
            // بتفضل جوه التطبيق على سطح الترجمة.
          } catch (_) {
            translated = null;
          }
          await shareVerseAsImage(
            verse: verse,
            surahName: surahName,
            palette: context.tarteelPalette,
            translation: translated,
          );
        }
      case VerseOption.save:
        await toggleVerseSaved(context, verse: verse);
      case VerseOption.translate:
        await TranslationVersePage.open(context,
            verse: verse, surahName: surahName);
    }
  }

  /// اختيار تكرار الآية من المشغّل نفسه (نفس خيارات القائمة).
  Future<void> _pickRepeat() async {
    final service = getIt<VersePlayerService>();
    final current = service.repeatTimes;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in <(int, String)>[
              (0, 'من غير تكرار'),
              (3, 'تكرار الآية ٣ مرات'),
              (5, 'تكرار الآية ٥ مرات'),
              (10, 'تكرار الآية ١٠ مرات'),
              (-1, 'تكرار الآية بلا نهاية'),
            ])
              ListTile(
                title: Text(option.$2),
                trailing: option.$1 == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(sheetContext).pop(option.$1),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    // مفيش setState: الكارت سامع `repeatTimesListenable` وبيرسم الرقم بنفسه.
    service.setRepeat(picked);
  }

  Future<void> _load() async {
    // تقسيم جاهز محقون (من الختمة أو من التبويب بعد التجميع): منعيدش تحميله
    // — `MushafPages.load` بيستخدم isolate كامل، فإعادته شغل مضاعف.
    if (widget.pages != null) {
      if (!mounted) return;
      setState(() => _pages = widget.pages);
      return;
    }
    try {
      final pages = await MushafPages.load(mushaf: widget.mushaf);
      if (!mounted) return;
      setState(() => _pages = pages);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  /// الموضع المحفوظ وحجم الخط (عيب R1-١). لو الصفحة المحفوظة مختلفة عن اللي
  /// فتحنا عليها، بنعمل متحكم جديد عليها بدل `jumpToPage` قبل ما الصفحات تترسم.
  Future<void> _restore() async {
    final scale = await MushafPosition.fontScale();
    if (!mounted) return;
    setState(() => _scale = scale);
    _refreshBookmark(_current);
    if (widget.initialPage != null) return;
    final saved = await MushafPosition.lastPage();
    if (!mounted || saved == _current) return;
    final pages = _pages;
    final target = pages == null ? saved : saved.clamp(1, pages.pages.length);
    final old = _controller;
    setState(() {
      _controller = PageController(initialPage: target - 1);
      _current = target;
    });
    old.dispose();
    _startDwell(target);
    _refreshBookmark(target);
  }

  @override
  void dispose() {
    _dwellTimer?.cancel();
    // المستمعات بتتشال مع الصفحة، وإلا بتفضل شغالة على مشغّل اتقفل.
    _versePlayer?.currentAyah.removeListener(_onAyahChanged);
    _versePlayer?.currentWord.removeListener(_onWordChanged);
    _playbackSub?.cancel();
    _playbackSub = null;
    _surahSub?.cancel();
    _surahSub = null;
    if (MushafPagesPage.debugState == this) MushafPagesPage.debugState = null;
    _playingWord.dispose();
    _surahProgressSignal.dispose();
    if (getIt.isRegistered<PageManager>()) {
      getIt<PageManager>().progressNotifier.removeListener(_onSurahProgress);
    }
    // مفيش dispose للمشغّل: ملك التطبيق، والتشغيل بيكمل بعد الصفحة.
    _controller.dispose();
    super.dispose();
  }

  /// بعد ٥ ثوانٍ على الصفحة، تُسجَّل مقروءة في الختمة النشطة.
  void _startDwell(int page) {
    _dwellTimer?.cancel();
    _dwellTimer = Timer(kDwell, () {
      if (!mounted || page != _current) return;
      if (!getIt.isRegistered<KhatmaRunsStore>()) return;
      getIt<KhatmaRunsStore>().recordPageRead(page);
    });
  }

  void _goTo(int page) {
    final pages = _pages;
    if (pages == null) return;
    final target = page.clamp(1, pages.pages.length);
    _controller.jumpToPage(target - 1);
    setState(() => _current = target);
    _startDwell(target);
    _onPageSettled(target);
  }

  /// كل صفحة بتتفتح بتتحفظ كموضع قراءة، وعلامتها بتتقرأ من التخزين.
  void _onPageSettled(int page) {
    MushafPosition.savePage(page);
    _refreshBookmark(page);
  }

  void _refreshBookmark(int page) {
    MushafPosition.isBookmarked(page).then((value) {
      if (mounted && page == _current) setState(() => _bookmarked = value);
    });
  }

  Future<void> _toggleBookmark(int page) async {
    final added = await MushafPosition.toggleBookmark(page);
    if (!mounted) return;
    setState(() => _bookmarked = added);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(added
          ? 'الصفحة ${arabicDigits(page)} بقت في العلامات'
          : 'شيلنا الصفحة ${arabicDigits(page)} من العلامات'),
      duration: const Duration(seconds: 2),
    ));
  }

  void _changeScale(double delta) {
    final next = (_scale + delta)
        .clamp(MushafPosition.minScale, MushafPosition.maxScale);
    setState(() => _scale = next);
    MushafPosition.saveFontScale(next);
  }

  Future<void> _openBookmarks() async {
    final pages = _pages;
    if (pages == null) return;
    final saved = await MushafPosition.bookmarks();
    if (!mounted) return;
    if (saved.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('مفيش صفحات معلّمة لسه — اضغط أيقونة العلامة في أي صفحة'),
        duration: Duration(seconds: 3),
      ));
      return;
    }
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(TarteelTokens.spaceMd),
              child: Text('العلامات المرجعية'),
            ),
            for (final page in saved)
              ListTile(
                leading: const Icon(Icons.bookmark),
                title: Text('صفحة ${arabicDigits(page)}'),
                subtitle: Text(
                  pages.surahNameOfPage(page) ?? '',
                ),
                onTap: () => Navigator.of(context).pop(page),
              ),
          ],
        ),
      ),
    );
    if (picked != null) _goTo(picked);
  }

  String _pageText() {
    final pages = _pages;
    if (pages == null) return '';
    final page = pages.page(_current);
    final buffer = StringBuffer();
    for (final verse in page.verses) {
      buffer.write('${verse.uthmani} ﴿${arabicDigits(verse.ayah)}﴾ ');
    }
    return buffer.toString().trim();
  }

  Future<void> _copyPage() async {
    final text = _pageText();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('اتنسخ نص صفحة ${arabicDigits(_current)}'),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _sharePage() async {
    final text = _pageText();
    if (text.isEmpty) return;
    final pages = _pages;
    final name = pages?.surahNameOfPage(_current);
    await SharePlus.instance.share(ShareParams(
      text: '${name == null ? '' : 'سورة $name — '}'
          'صفحة ${arabicDigits(_current)}\n\n$text',
    ));
  }

  void _openTafsir() {
    final pages = _pages;
    if (pages == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => TafsirSheet(
        verses: pages.page(_current).verses,
        mushaf: pages.mushaf,
      ),
    );
  }

  void _onMenu(String value) {
    switch (value) {
      case 'surahText':
        _openSurahText();
      case 'bookmarks':
        _openBookmarks();
      case 'zoomIn':
        _changeScale(0.1);
      case 'zoomOut':
        _changeScale(-0.1);
      case 'copy':
        _copyPage();
      case 'share':
        _sharePage();
    }
  }

  Future<void> _pickPage() async {
    final pages = _pages;
    if (pages == null) return;
    final value = await showDialog<int>(
      context: context,
      builder: (context) => _PageNumberDialog(
        current: _current,
        total: pages.pages.length,
      ),
    );
    if (value != null) _goTo(value);
  }

  Future<void> _pickJuz() async {
    final pages = _pages;
    if (pages == null) return;
    final juz = await showDialog<int>(
      context: context,
      builder: (context) =>
          _JuzPickerDialog(currentJuz: pages.page(_current).juz),
    );
    if (juz != null) {
      final page = pages.juzStarts[juz];
      if (page != null) _goTo(page);
    }
  }

  @override
  Widget build(BuildContext context) {
    debugMushafShellBuilds++;
    // عدّاد إعادات بناء الصفحة — بيطبع بس في بناء التشخيص (DIAG)، والبناء
    // اللي بيطلع للمستخدم مش بيطبعه. الغرض: قياس عدد إعادات البناء قبل/بعد
    // نقل التقدّم والتكرار للكارت.
    if (diagnosticsEnabled()) {
      // ignore: avoid_print
      print('mushaf_shell_builds=$debugMushafShellBuilds');
    }
    final colors = Theme.of(context).colorScheme;
    final pages = _pages;

    final verses = _playingVerse;
    // الحالة التانية في §١٩٫٤: تلاوة متصلة (السورة كاملة من التبويب أو من
    // الفهرس) — المشغّل الرئيسي شغّال ومفيش آية مختارة. قبل كده كان الصوت
    // بيمشي والشاشة ساكتة: مفيش كارت ولا علامة ولا طريقة توقف.
    final continuousSurah = verses == null ? _continuousSurahId() : null;
    // إشارة الوقفة من المشغّل اللي شغّال فعلًا: الآية-آية ليه مشغّله،
    // والتلاوة المتصلة ليها PageManager.
    final ValueListenable<bool> stalledSignal =
        verses != null && _versePlayer != null
            ? _versePlayer!.stalledNotifier
            : (getIt.isRegistered<PageManager>()
                ? getIt<PageManager>().stalledNotifier
                : const AlwaysStoppedAnimation<bool>(false));
    final playerCard = verses != null
        ? ReadingPlayerCard(
            reciterName: _reciterName,
            statusLine: readingPlayerStatus(
              ayah: verses.ayah,
              total: _ayahCountOf(verses.surah),
              playing: _playing,
            ),
            playing: _playing,
            progress: 0,
            progressListenable: _versePlayer?.progress,
            onPlayPause: _togglePlayPause,
            onPrevious: () => _stepVerse(-1),
            onNext: () => _stepVerse(1),
            // الحالة من المشغّل الواحد، فالزرار بيفضل صادق بعد قفل الشاشة.
            // الكارت بيسمع الرقم بنفسه، فمفيش setState للصفحة لما يتغيّر.
            repeatTimesListenable:
                getIt<VersePlayerService>().repeatTimesListenable,
            onRepeat: _pickRepeat,
          )
        : continuousSurah == null
            ? null
            : ReadingPlayerCard(
                reciterName: _reciterName,
                statusLine:
                    _playing ? 'تلاوة متصلة' : 'تلاوة متصلة · موقوفة',
                playing: _playing,
                // تقدّم السورة مش داخل الآية (§١٩٫٤).
                progress: 0,
                progressListenable: _surahProgressSignal,
                onPlayPause: _togglePlayPause,
                onPrevious: () => getIt<AudioHandler>().skipToPrevious(),
                onNext: () => getIt<AudioHandler>().skipToNext(),
                // التكرار ميزة آية-آية، فمفيش زرار في الحالة المتصلة.
              );

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        // رجوع مرئي على شكل §١٩٫١: شريحة ٣٢×٣٢ بنصف قطر ١١ جوه مساحة لمس
        // ٤٨×٤٨. الشكل من المواصفات، ومساحة اللمس من المنصّة.
        leading: Navigator.of(context).canPop()
            ? SizedBox(
                width: kMinInteractiveDimension,
                height: kMinInteractiveDimension,
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Center(
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(11),
                        color: Theme.of(context).colorScheme.surface,
                      ),
                      child: const Icon(Icons.arrow_back, size: 20),
                    ),
                  ),
                ),
              )
            : null,
        // R1 (١٢ ديسمبر ٢٠٢٦): العنوان كان بيتقصّ على ٣٩٠ عرض («المصحف ·
        // صفحة …») لأن الشريط فيه رجوع + ٣ أزرار. FittedBox بيصغّر النص بدل
        // ما يقصّه، فالنص الكامل يفضل مقروء.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            pages == null
                ? 'المصحف'
                : 'المصحف · صفحة ${arabicDigits(_current)}',
          ),
        ),
        actions: [
          if (pages != null) ...[
            _HeaderChip(
              tooltip: _playing ? 'إيقاف التلاوة' : 'تشغيل التلاوة',
              icon: _playing ? Icons.pause : Icons.play_arrow,
              onTap: _togglePlaybackFromHeader,
            ),
            IconButton(
              tooltip: 'التفسير',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: _openTafsir,
            ),
            IconButton(
              tooltip: _bookmarked ? 'شيل العلامة' : 'علامة مرجعية',
              icon: Icon(_bookmarked ? Icons.bookmark : Icons.bookmark_border),
              onPressed: () => _toggleBookmark(_current),
            ),
            PopupMenuButton<String>(
              tooltip: 'خيارات الصفحة',
              onSelected: _onMenu,
              itemBuilder: (context) => const [
                // بند ٤ (٢٤ ديسمبر ٢٠٢٦): «عرض المصحف بصفحات جانب النص
                // القرآني». مكانه في قائمة الصفحة مش في الشريط: الشريط كان
                // فيه ٥ أزرار، وزرار زيادة بيزوّد الزحمة وبيغيّر صور
                // الـgolden من غير داعي.
                PopupMenuItem(
                  value: 'surahText',
                  child: Text('عرض نص السورة'),
                ),
                PopupMenuItem(
                  value: 'bookmarks',
                  child: Text('العلامات المرجعية'),
                ),
                PopupMenuItem(value: 'zoomIn', child: Text('تكبير الخط')),
                PopupMenuItem(value: 'zoomOut', child: Text('تصغير الخط')),
                PopupMenuItem(value: 'copy', child: Text('نسخ نص الصفحة')),
                PopupMenuItem(value: 'share', child: Text('مشاركة الصفحة')),
              ],
            ),
          ],
        ],
      ),
      body: Stack(
        children: [
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(TarteelTokens.spaceLg),
                child: Text(
                  'تعذّر تحميل صفحات المصحف',
                  style: TextStyle(color: colors.error),
                ),
              ),
            )
          else if (pages == null)
            const Center(child: CircularProgressIndicator())
          else
            Column(
              children: [
                Expanded(
                  // المشغّل عائم فوق الصفحة، فمساحة النص لازم تسيبه: ارتفاع
                  // الكارت المقاس + فاصل. من غير كده آخر سطرين بيقعدوا تحته.
                  child: ValueListenableBuilder<double>(
                    valueListenable: ReadingPlayerCard.measuredHeight,
                    builder: (context, cardHeight, child) => Padding(
                      padding: EdgeInsets.only(
                        bottom: playerCard == null ? 0 : cardHeight + _cardGap,
                      ),
                      child: child,
                    ),
                    child: PageView.builder(
                    controller: _controller,
                    itemCount: pages.pages.length,
                    onPageChanged: (index) {
                      setState(() => _current = index + 1);
                      _startDwell(index + 1);
                      _onPageSettled(index + 1);
                    },
                    itemBuilder: (context, index) => _PageView(
                      page: pages.pages[index],
                      surahName: pages.surahNameOfPage(index + 1),
                      mushaf: pages.mushaf,
                      fontScale: _scale,
                      onVerseTap: _openVerseActions,
                      highlighted: _playingVerse,
                      playingWord: _playingWord,
                      highlightStyle: _highlightStyle,
                    ),
                    ),
                  ),
                ),
                _BottomBar(
                  page: pages.page(_current),
                  onPageTap: _pickPage,
                  onJuzTap: _pickJuz,
                ),
              ],
            ),
          // مشغّل التلاوة داخل الصفحة: بيظهر وقت التلاوة بس، ومابيغادرهاش.
          if (playerCard != null)
            Positioned(
              left: ReadingPlayerCard.sideInset,
              right: ReadingPlayerCard.sideInset,
              bottom: ReadingPlayerCard.bottomOffsetFor(context),
              // ١٧ ديسمبر ٢٠٢٦: «الاتصال واقف» سطر فوق كارت المشغّل، مش
              // فوقه بالمعنى اللي بيغطي — الكارت نفسه عايم، والسطر بيقف
              // فوقه في نفس العمود فمش بيغطي محتواه.
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: stalledSignal,
                    builder: (context, stalled, _) => ConnectionStalledNotice(
                      visible: stalled,
                      onRetry: _retryStalled,
                    ),
                  ),
                  playerCard,
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// يحسب أكبر حجم خط يخلي نص الصفحة يدخل كامل في الارتفاع المتاح بدون قص.
///
/// عيب ٤ (١٠ ديسمبر ٢٠٢٦): الصفحة كانت `SingleChildScrollView` بخط ثابت ٢١،
/// فالصفحات الطويلة كانت بتتقص من تحت وشريط التنقل بيبان فوقها. الحل: قياس
/// فعلي بـ`TextPainter` وبحث ثنائي على الحجم، فالصفحة تاخد الارتفاع المتاح
/// بالظبط والنص يتوزّع جواها من غير قص ولا تمرير.
double fitMushafFontSize({
  required double maxWidth,
  required double maxHeight,
  required List<InlineSpan> Function(double fontSize) buildSpans,
  required TextStyle baseStyle,
  TextDirection textDirection = TextDirection.rtl,
  double minFontSize = 11,
  double maxFontSize = 26,
}) {
  double heightAt(double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
        children: buildSpans(fontSize),
        style: baseStyle.copyWith(fontSize: fontSize),
      ),
      textDirection: textDirection,
      textAlign: TextAlign.justify,
    )..layout(maxWidth: maxWidth);
    return painter.height;
  }

  return fitFontSize(
    heightAt: heightAt,
    maxHeight: maxHeight,
    minFontSize: minFontSize,
    maxFontSize: maxFontSize,
  );
}

/// نفس بحث `fitMushafFontSize` بس بأي دالة ارتفاع (صفحة فيها أكتر من سورة).
double fitFontSize({
  required double Function(double fontSize) heightAt,
  required double maxHeight,
  double minFontSize = 11,
  double maxFontSize = 26,
}) {
  if (heightAt(maxFontSize) <= maxHeight) return maxFontSize;
  if (heightAt(minFontSize) > maxHeight) return minFontSize;

  var low = minFontSize;
  var high = maxFontSize;
  for (var i = 0; i < 12; i++) {
    final mid = (low + high) / 2;
    if (heightAt(mid) <= maxHeight) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return low;
}

/// مفتاح نص كل سورة في صفحة المصحف، عشان الاختبارات تقيس حجم الخط فعليًا
/// (R1-١: التكبير لازم يغيّر الرسم، مش بس الحدود). المفتاح فيه رقم أول آية
/// عشان يبقى فريد لما الصفحة فيها أكتر من سورة (صفحة ٦٠٤ فيها تلاتة).
Key mushafVerseTextKeyFor(int surah, int ayah) =>
    ValueKey<String>('mushaf_verse_text_${surah}_$ayah');

/// بداية أي مفتاح لنص سورة — للبحث في الاختبارات.
const String mushafVerseTextKeyPrefix = 'mushaf_verse_text_';

/// جزء من الصفحة: آيات متصلة، وله اسم سورة وبسملة لو السورة بدأت هنا.
class _Segment {
  const _Segment({required this.verses, this.surah, this.basmala});

  final List<QuranVerse> verses;
  final QuranSurah? surah;
  final String? basmala;
}

class _PageView extends StatefulWidget {
  const _PageView({
    required this.page,
    this.surahName,
    this.mushaf,
    this.fontScale = 1,
    this.onVerseTap,
    this.highlighted,
    this.playingWord,
    this.highlightStyle = VerseHighlightStyle.color,
  });

  final MushafPageData page;
  final String? surahName;
  final QuranMushaf? mushaf;
  final double fontScale;

  /// دوسة على آية في الصفحة. [Rect] هو مكان الآية على الشاشة (لتثبيت
  /// البطاقة تحتها). null = الصفحة للقراءة بس.
  final void Function(QuranVerse verse, Rect? anchor)? onVerseTap;

  /// الآية المعلَّمة (اللي بتتقرا دلوقتي) في الصفحة دي.
  final ({int surah, int ayah})? highlighted;

  /// الكلمة المعلَّمة جوه الآية دي في وضع كلمة-كلمة (١ = أول كلمة).
  ///
  /// notifier مش قيمة: التغيّر بيوصل للآية نفسها بس بدل ما الصفحة كلها تتبني.
  final ValueListenable<int?>? playingWord;

  /// شكل علامة المتابعة من الإعدادات.
  final VerseHighlightStyle highlightStyle;

  static const double _minFontSize = 11;
  static const double _maxFontSize = 26;

  @override
  State<_PageView> createState() => _PageViewState();
}

/// منفذ للاختبار: مستمعات الدوس في آخر صفحة اتبنت (العدد والمفاتيح).
///
/// ٢١ ديسمبر ٢٠٢٦ — العيب اللي عمل الـANR كان في `_PageViewState`، والحالة
/// دي خاصة، فالاختبار بيوصلها من هنا بدل ما يسمّي النوع.
@visibleForTesting
({int count, List<String> keys}) Function()? debugRecognizerProbe;

class _PageViewState extends State<_PageView> {
  static const double _minFontSize = _PageView._minFontSize;
  static const double _maxFontSize = _PageView._maxFontSize;

  // الجسد تحت مكتوب على أسماء الحقول دي؛ الجetters بتحافظ عليه زي ما هو.
  MushafPageData get page => widget.page;
  String? get surahName => widget.surahName;
  QuranMushaf? get mushaf => widget.mushaf;
  double get fontScale => widget.fontScale;

  /// مستمعات الدوس على الآيات: لازم تتشال مع الصفحة، وإلا بتتسرّب.
  ///
  /// ٢١ ديسمبر ٢٠٢٦ — **سبب الـANR:** كانت بتتعمل من أول وجديد في كل بناء،
  /// والبناء بيتكرر مع كل كلمة في وضع كلمة-كلمة. يعني كل كلمة بتضيف مستمع
  /// جديد لكل آية في المقطع، وما بيتشالش غير مع الصفحة: بعد دقيقة تلاوة
  /// بيبقى فيه آلاف المستمعات في ساحة الإيماءات، فالهيت-تيست والـarena
  /// بيبطّوا لحد ما الدوسة تستنى ثواني — وده بالحرف اللي الـlogcat قاله:
  /// `Input dispatching timed out (Waited 5005ms for MotionEvent)`.
  /// الإصلاح: مستمع واحد لكل آية، بيتعمل أول مرة وبيتعاد استخدامه.
  final List<TapGestureRecognizer> _recognizers = <TapGestureRecognizer>[];
  final Map<String, TapGestureRecognizer> _recognizerCache =
      <String, TapGestureRecognizer>{};

  /// مفاتيح نصوص الصفحة وأماكن آياتها: البطاقة بتتثبّت من مكان الآية.
  final Map<GlobalKey, MushafVerseMarks> _textKeys =
      <GlobalKey, MushafVerseMarks>{};

  /// مفتاح ثابت لكل مقطع صفحة، عشان نلاقي فقرة الرسم وقت الدوس.
  final Map<String, GlobalKey> _segmentKeys = <String, GlobalKey>{};

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    if (debugRecognizerProbe != null) debugRecognizerProbe = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    debugMushafPageViewBuilds++;
    debugRecognizerProbe = () =>
        (count: _recognizers.length, keys: _recognizerCache.keys.toList());
    final colors = Theme.of(context).colorScheme;
    final baseStyle = TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: _maxFontSize,
      height: 1.75,
      color: colors.onSurface,
    );

    // الصفحات القصيرة (سور قصيرة) تتوسّط بدل ما تتوزّع بفراغات كبيرة، لأن
    // التسطير الكامل بيسيب فراغات واسعة لما الأسطر قليلة (عيب R1-٧).
    final align =
        page.verses.length <= 8 ? TextAlign.center : TextAlign.justify;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceSm,
        TarteelTokens.spaceXs,
        TarteelTokens.spaceSm,
        TarteelTokens.spaceXs,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceSm,
          TarteelTokens.spaceXs,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceXs,
        ),
        decoration: BoxDecoration(
          // إطار الصفحة: يخلي النص في مساحة قراءة محددة زي المصحف المطبوع.
          border: Border.all(color: colors.outlineVariant, width: 1),
          borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ترويسة الصفحة: الجزء واسم السورة الحالية (تحسين تخطيط المصحف).
            Row(
              children: [
                Text(
                  'جزء ${arabicDigits(page.juz)}',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 11,
                    color: colors.outline,
                  ),
                ),
                const Spacer(),
                Text(
                  surahName ?? page.startsSurah?.name ?? 'المصحف',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 11,
                    color: colors.outline,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            if (page.startsSurah != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    colors.primary.withValues(alpha: 0.12),
                    colors.surface,
                  ),
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
                ),
                child: Text(
                  'سورة ${page.startsSurah!.name}',
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: TarteelTokens.headingFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
              ),
              if (page.basmala != null)
                Padding(
                  padding: const EdgeInsets.only(top: TarteelTokens.spaceXs),
                  child: Text(
                    page.basmala!,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 18,
                      height: 1.9,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              const SizedBox(height: TarteelTokens.spaceXs),
            ],
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  double heightAt(double size) => _heightAt(
                        colors,
                        baseStyle,
                        size,
                        constraints.maxWidth,
                        align,
                      );
                  // هامش أمان: قياس `TextPainter` بيطلع أقصر من التخطيط
                  // الفعلي بشوية (تباعد الأسطر بيتقرّب لأعلى)، والفرق ده كان
                  // بيعمل فيض ٢٢ بكسل في صفحة بداية الجزء ٣٠، وأكتر في الصفحات
                  // اللي فيها أكتر من سورة (كل عنوان سورة بياخد سطر كامل).
                  final margin = 16.0 +
                      8.0 * _segments().where((s) => s.surah != null).length;
                  // R1-١ (١١ ديسمبر ٢٠٢٦): التكبير كان بيوسّع حدود البحث فقط
                  // (`minSize`/`maxSize` = الحد × المعامل)، والبحث بيرجع أكبر
                  // حجم يدخل ارتفاع الصفحة، فكان بيرجع لنفس الحجم قبل وبعد
                  // التكبير — صفحة ٥٥٢ كانت متطابقة بايت ببايت. دلوقتي بنحسب
                  // الحجم اللي يدخل الصفحة مرة واحدة، وبعدين بنضرب الناتج في
                  // معامل التكبير، فالخط بيكبر فعلًا والصفحة بتتمرّر رأسيًا.
                  final fitted = fitFontSize(
                    heightAt: heightAt,
                    maxHeight: constraints.maxHeight - margin,
                    minFontSize: _minFontSize,
                    maxFontSize: _maxFontSize,
                  );
                  final size = (fitted * fontScale).clamp(
                      _minFontSize, _maxFontSize * MushafPosition.maxScale);
                  final content = _content(colors, baseStyle, size, align);
                  // لو الصفحة أطول من المساحة (أطول صفحة بأصغر حجم، أو أي صفحة
                  // بعد التكبير) بنسمح بالتمرير بدل ما يتقص نص.
                  final needsScroll =
                      heightAt(size) > constraints.maxHeight - margin + 0.5;
                  return needsScroll
                      ? SingleChildScrollView(child: content)
                      : Align(alignment: Alignment.topCenter, child: content);
                },
              ),
            ),
            // رقم الصفحة في التذييل، زي المصحف.
            Text(
              arabicDigits(page.index),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 11,
                color: colors.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// الصفحة مقسومة على السور: كل سورة تبدأ في الصفحة ليها عنوان وبسملة.
  /// عيب R1-٣: صفحة ٦٠٤ كان فيها الإخلاص والفلق والناس وعنوان الإخلاص بس.
  List<_Segment> _segments() {
    final segments = <_Segment>[];
    var verses = <QuranVerse>[];
    QuranSurah? headerSurah;
    String? headerBasmala;
    var isFirstSegment = true;

    void flush() {
      if (verses.isEmpty) return;
      segments.add(_Segment(
        verses: verses,
        surah: headerSurah,
        basmala: headerBasmala,
      ));
      verses = <QuranVerse>[];
      headerSurah = null;
      headerBasmala = null;
    }

    for (final verse in page.verses) {
      if (verse.ayah == 1) {
        flush();
        // أول سورة في الصفحة ليها بانر فوق أصلًا، فمش بنكرر اسمها.
        if (!(isFirstSegment && page.startsSurah != null)) {
          final surah = mushaf?.surah(verse.surah);
          headerSurah = surah;
          if (surah != null &&
              !QuranRepository.surahsWithoutBasmala.contains(verse.surah)) {
            headerBasmala = surah.basmala;
          }
        }
        isFirstSegment = false;
      }
      verses.add(verse);
    }
    flush();
    return segments;
  }

  Widget _content(
    ColorScheme colors,
    TextStyle baseStyle,
    double fontSize,
    TextAlign align,
  ) {
    final segments = _segments();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final segment in segments) ...[
          if (segment.surah != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                'سورة ${segment.surah!.name}',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: fontSize * 0.78,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),
          if (segment.basmala != null)
            Text(
              segment.basmala!,
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: fontSize * 0.9,
                height: 1.6,
                color: colors.onSurface,
              ),
            ),
          _verseText(segment, colors, fontSize, baseStyle, align),
        ],
      ],
    );
  }

  double _heightAt(
    ColorScheme colors,
    TextStyle baseStyle,
    double fontSize,
    double maxWidth,
    TextAlign align,
  ) {
    var total = 0.0;
    double measure(InlineSpan span, TextStyle style, TextAlign textAlign) {
      final painter = TextPainter(
        text: TextSpan(children: [span], style: style),
        textDirection: TextDirection.rtl,
        textAlign: textAlign,
      )..layout(maxWidth: maxWidth);
      return painter.height;
    }

    for (final segment in _segments()) {
      if (segment.surah != null) {
        total += measure(
          TextSpan(text: 'سورة ${segment.surah!.name}'),
          TextStyle(
            fontFamily: TarteelTokens.headingFontFamily,
            fontSize: fontSize * 0.78,
            height: 1.4,
            fontWeight: FontWeight.w600,
          ),
          TextAlign.center,
        );
      }
      if (segment.basmala != null) {
        total += measure(
          TextSpan(text: segment.basmala),
          TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: fontSize * 0.9,
            height: 1.6,
          ),
          TextAlign.center,
        );
      }
      total += measure(
        TextSpan(
            children: _spans(segment, colors, fontSize, interactive: false)),
        baseStyle.copyWith(fontSize: fontSize),
        align,
      );
    }
    return total;
  }

  /// نص الآيات مع العلامات اللي وراه (رسّام للتمييز وشريط الهامش).
  Widget _verseText(
    _Segment segment,
    ColorScheme colors,
    double fontSize,
    TextStyle baseStyle,
    TextAlign align,
  ) {
    Widget withWord(int? highlightedWord) {
      final built = buildMushafVerseText(
        verses: segment.verses,
        colors: colors,
        fontSize: fontSize,
        recognizerFor: _recognizerFor,
        highlighted: widget.highlighted,
        highlightedWord: highlightedWord,
        style: widget.highlightStyle,
        wordWashAlpha: 0.15,
      );
      final textKey = mushafVerseTextKeyFor(
          segment.verses.first.surah, segment.verses.first.ayah);
      final segmentId =
          '${segment.verses.first.surah}:${segment.verses.first.ayah}';
      final segmentKey = _segmentKeys.putIfAbsent(segmentId, () => GlobalKey());
      _textKeys[segmentKey] = built.marks;
      return _segmentText(
          segmentKey, textKey, built, baseStyle, align, colors, fontSize);
    }

    final word = widget.playingWord;
    // الجزء اللي فيه الآية المعلَّمة بس هو اللي بيتبني مع كل كلمة. باقي
    // الأجزاء في الصفحة ثابتة — وإلا كل كلمة كانت هتعيد بناء الصفحة كلها
    // من طريق تاني (٣ أجزاء = ٣ rebuilds لكل كلمة).
    final highlighted = widget.highlighted;
    final isHighlightedSegment = highlighted != null &&
        segment.verses.any((v) =>
            v.surah == highlighted.surah && v.ayah == highlighted.ayah);
    if (word == null || !isHighlightedSegment) return withWord(word?.value);
    return ValueListenableBuilder<int?>(
      valueListenable: word,
      builder: (context, current, _) => withWord(current),
    );
  }

  Widget _segmentText(
    GlobalKey segmentKey,
    Key textKey,
    ({List<InlineSpan> spans, MushafVerseMarks marks}) built,
    TextStyle baseStyle,
    TextAlign align,
    ColorScheme colors,
    double fontSize,
  ) {
    return KeyedSubtree(
      key: segmentKey,
      child: MushafPageText(
        // مفتاح للنص نفسه: اختبار R1-١ بيقيس حجم الخط ورسم الصفحة منه.
        textKey: textKey,
        spans: built.spans,
        marks: built.marks,
        style: baseStyle.copyWith(fontSize: fontSize),
        textAlign: align,
        accent: colors.primary,
        highlightStyle: widget.highlightStyle,
        washAlpha: 0.15,
      ),
    );
  }

  /// أول `RenderParagraph` جوه شجرة الرسم (النص جوه رسّام العلامات).
  RenderParagraph? _paragraphIn(RenderObject? root) {
    if (root == null) return null;
    if (root is RenderParagraph) return root;
    RenderParagraph? found;
    root.visitChildren((child) {
      found ??= _paragraphIn(child);
    });
    return found;
  }

  /// الآيات متصلة كما في المصحف (المنطق في `mushafVerseSpans`).
  List<InlineSpan> _spans(
    _Segment segment,
    ColorScheme colors,
    double fontSize, {
    bool interactive = true,
  }) {
    return mushafVerseSpans(
      verses: segment.verses,
      colors: colors,
      fontSize: fontSize,
      interactive: interactive,
      recognizerFor: interactive ? _recognizerFor : null,
      highlighted: widget.highlighted,
      highlightedWord: widget.playingWord?.value,
      style: widget.highlightStyle,
      // ٢١ ديسمبر ٢٠٢٦: غسيل واحد خفيف (٠٫١٥) بدل طبقتين — الكلمة تفضل مقروءة.
      wordWashAlpha: 0.15,
    );
  }

  /// مستمع دوسة لآية واحدة (لو الصفحة بتفتح خيارات). بيتشال مع الصفحة.
  TapGestureRecognizer? _recognizerFor(QuranVerse verse) {
    if (widget.onVerseTap == null) return null;
    final key = '${verse.surah}:${verse.ayah}';
    final cached = _recognizerCache[key];
    if (cached != null) return cached;
    final recognizer = TapGestureRecognizer()
      // **الكولباك بيتقرا وقت الدوس، مش وقت الإنشاء.** المستمع بقى معاد
      // استخدامه، فلو قبض على `widget.onVerseTap` وقت الإنشاء هيفضل شغال
      // بكولباك قديم بعد أي إعادة بناء — يعني الدوس ينفّذ على سياق قديم.
      // القبض هنا على `this` بس، والآية نفسها ثابتة بمفتاح surah:ayah.
      ..onTap = () {
        final handler = widget.onVerseTap;
        if (handler != null) handler(verse, _anchorFor(verse));
      };
    _recognizers.add(recognizer);
    _recognizerCache[key] = recognizer;
    return recognizer;
  }

  /// مكان الآية على الشاشة من صناديق أسطرها في الفقرة المرسومة.
  ///
  /// من غير الحساب ده البطاقة مش هتعرف تثبت تحت الآية، وهو الفرق بين سطح
  /// خيارات مصحفي وبين bottom sheet.
  Rect? _anchorFor(QuranVerse verse) {
    for (final entry in _textKeys.entries) {
      final range = entry.value.rangeOf(verse.surah, verse.ayah);
      if (range == null) continue;
      final render = _paragraphIn(entry.key.currentContext?.findRenderObject());
      if (render == null) continue;
      final boxes = render.getBoxesForSelection(TextSelection(
        baseOffset: range.start,
        extentOffset: range.end,
      ));
      if (boxes.isEmpty) continue;
      var rect = Rect.fromLTRB(
        boxes.first.left,
        boxes.first.top,
        boxes.first.right,
        boxes.first.bottom,
      );
      for (final box in boxes.skip(1)) {
        rect = rect.expandToInclude(
            Rect.fromLTRB(box.left, box.top, box.right, box.bottom));
      }
      return rect.shift(render.localToGlobal(Offset.zero));
    }
    return null;
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.page,
    required this.onPageTap,
    required this.onJuzTap,
  });

  final MushafPageData page;
  final VoidCallback onPageTap;
  final VoidCallback onJuzTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Container(
        // padding رأسي ٢ بدل ٦: الأزرار بقت ٤٨ (FR-24)، فالمساحة الزيادة
        // اتاخدت من الحشو بدل ما الشريط يفيض.
        padding: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceSm,
          vertical: 2,
        ),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            colors.primary.withValues(alpha: 0.06),
            colors.surface,
          ),
          border: Border(
            top: BorderSide(color: colors.primary.withValues(alpha: 0.12)),
          ),
        ),
        // الشريط كان بيفيض ١٤ بكسل على ٣٩٠ (Row غير مرن)، وده كان بيخلي
        // شريط التنقل يركب على آخر سطر. الوسط بقى مرن والطرفين بحجمهم.
        child: Row(
          children: [
            TextButton.icon(
              onPressed: onJuzTap,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                // FR-24: هدف اللمس ٤٨ على الأقل. visualDensity.compact كان
                // بينزّل ارتفاع الزر لـ٤٠ (قياس labeledTapTargetGuideline).
                minimumSize: const Size(0, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: Text('الجزء ${arabicDigits(page.juz)}'),
            ),
            // ٢١ ديسمبر ٢٠٢٦ (ملاحظة الأب): الشريط كان فيه كلمتين «صفحة» —
            // واحدة في النص «صفحة ١» وواحدة زرار على الشمال. بقى فيه واحدة
            // بس: «صفحة ١» نفسها هي الزرار اللي بيفتح «اذهب إلى صفحة»، زي
            // «الجزء ١» بالظبط على الطرف التاني.
            Expanded(
              child: TextButton(
                onPressed: onPageTap,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                child: Text(
                  'صفحة ${arabicDigits(page.index)}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    color: colors.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageNumberDialog extends StatefulWidget {
  const _PageNumberDialog({required this.current, required this.total});

  final int current;
  final int total;

  @override
  State<_PageNumberDialog> createState() => _PageNumberDialogState();
}

class _PageNumberDialogState extends State<_PageNumberDialog> {
  // عيب R1-٢: الحقل كان بيفتح على الرقم الحالي من غير تحديد، فكتابة ٥ على
  // «1» كانت بتطلع «15». الحقل بقى محدد بالكامل، وكتابة أي رقم تستبدله.
  late final String _initial = '${widget.current}';
  late final TextEditingController _controller = TextEditingController(
    text: _initial,
  )..selection = TextSelection(
      baseOffset: 0,
      extentOffset: _initial.length,
    );

  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = int.tryParse(
      _controller.text
          .replaceAllMapped(
            RegExp(r'[٠-٩]'),
            (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
          )
          .trim(),
    );
    if (value == null || value < 1 || value > widget.total) {
      setState(() =>
          _error = 'اكتب رقم صفحة من ١ إلى ${arabicDigits(widget.total)}');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اذهب إلى صفحة'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: 'رقم الصفحة ١ - ${arabicDigits(widget.total)}',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('اذهب'),
        ),
      ],
    );
  }
}

class _JuzPickerDialog extends StatelessWidget {
  const _JuzPickerDialog({required this.currentJuz});

  final int currentJuz;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('اذهب إلى جزء'),
      content: SizedBox(
        width: 320,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var juz = 1; juz <= 30; juz++)
              InkWell(
                onTap: () => Navigator.of(context).pop(juz),
                borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
                child: Container(
                  width: 44,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: juz == currentJuz
                        ? colors.primary.withValues(alpha: 0.22)
                        : colors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
                  ),
                  child: Text(
                    arabicDigits(juz),
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 13,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
      ],
    );
  }
}

/// تحكّم في رأس صفحة المصحف: شريحة ٣٢×٣٢ بنصف قطر ١١ جوه مساحة لمس ≥٤٨.
///
/// الشكل من §١٩٫١، ومساحة اللمس من المنصّة. مصدر واحد للرجوع وزر التلاوة،
/// عشان مايبقوش نسختين من نفس المقاس.
class _HeaderChip extends StatelessWidget {
  const _HeaderChip({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: kMinInteractiveDimension,
        height: kMinInteractiveDimension,
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                color: colors.surface,
              ),
              child: Icon(icon, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

/// آخر آية يتوقف عندها التشغيل حسب وضع «تشغيل آية آية» في الإعدادات.
///
/// مفعّل ⇒ آخر آية في الصفحة (آية آية). مقفول ⇒ آخر آية في السورة
/// (تلاوة متصلة). لو عدد آيات السورة مش معروف، منقفش عند الصفحة زي الأول.
int lastAyahForVersePlayback({
  required bool versePlayback,
  required int pageLastAyah,
  required int surahAyahCount,
}) {
  if (versePlayback) return pageLastAyah;
  return surahAyahCount > 0 ? surahAyahCount : pageLastAyah;
}

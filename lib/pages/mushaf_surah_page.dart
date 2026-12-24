import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/components/verse_cell.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/components/reading_player_card.dart';
import 'package:quran_fi/components/verse_options_card.dart';
import 'package:quran_fi/pages/translation_verse_page.dart';
import 'package:quran_fi/pages/verse_actions_sheet.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/mushaf_position.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:share_plus/share_plus.dart';

/// شاشة قراءة سورة: النص العثماني كاملًا مع أرقام الآيات.
///
/// R1-٢ (١١ ديسمبر ٢٠٢٦): الشاشة كانت عنوانًا وزر رجوع وبس، فالسورة اللي
/// بتتفتح من فهرس المصحف مكنش فيها تفسير ولا علامة ولا نسخ ولا مشاركة ولا
/// تكبير خط — عكس شاشة «صفحات» اللي فيها كل ده. دلوقتي الشاشتين ليهم نفس
/// الإجراءات، والعلامة المرجعية بتحفظ أول صفحة فيها السورة فبتظهر في قائمة
/// علامات شاشة الصفحات زي أي علامة تانية.
class MushafSurahPage extends StatefulWidget {
  const MushafSurahPage({
    super.key,
    required this.mushaf,
    required this.surah,
    this.focusAyah,
    this.pages,
  });

  final QuranMushaf mushaf;
  final QuranSurah surah;

  /// آية تُفتح الشاشة عندها (قادمة من نتائج البحث).
  final int? focusAyah;

  /// تقسيم الصفحات لو المُنادي عنده واحد جاهز (وإلا يُحمَّل عند الحاجة).
  final MushafPages? pages;

  @override
  State<MushafSurahPage> createState() => _MushafSurahPageState();
}

class _MushafSurahPageState extends State<MushafSurahPage> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _focusKey = GlobalKey();

  MushafPages? _pages;
  double _scale = 1;

  /// تشغيل آية-آية: العلَم بيتحرّك مع كل آية، والصفحة بتتابع وتعلّم.
  VersePlayer? _versePlayer;
  int? _playingAyah;
  final ReadingSettings _readingSettings = const ReadingSettings();
  bool _versePlaybackEnabled = true;
  VerseHighlightStyle _highlightStyle = VerseHighlightStyle.color;

  /// وضع كلمة-كلمة من الإعدادات (بيتقري مرة عند الفتح).
  bool _wordByWord = false;

  /// الترجمة تحت الآيات (بتتحمّل مرة وتتخزن).
  bool _showTranslation = false;

  /// ترجمة السورة من الأصل المضمّن (نور الدولية). النص بيتعرض زي ما هو.
  Map<int, TranslatedVerse>? _translation;
  static final TranslationSource _translationSource = TranslationSource();
  final Map<int, GlobalKey> _verseKeys = <int, GlobalKey>{};
  bool _bookmarked = false;
  bool _resolvingBookmark = false;

  static const double _baseFontSize = 22;

  List<QuranVerse> get _verses => widget.mushaf.versesOf(widget.surah.index);

  @override
  void initState() {
    super.initState();
    _pages = widget.pages;
    if (widget.focusAyah != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealFocus());
    }
    _restore();
  }

  /// حجم الخط المحفوظ (نفس مفتاح شاشة الصفحات) وحالة العلامة.
  Future<void> _restore() async {
    final scale = await MushafPosition.fontScale();
    final enabled = await _readingSettings.versePlaybackEnabled();
    final style = await _readingSettings.highlightStyle();
    final wordByWord = await _readingSettings.wordByWordEnabled();
    if (!mounted) return;
    setState(() {
      _scale = scale;
      _versePlaybackEnabled = enabled;
      _highlightStyle = style;
      _wordByWord = wordByWord;
    });
    _versePlayer?.wordByWord = wordByWord;
    await _refreshBookmark();
  }

  void _revealFocus() {
    final context = _focusKey.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.12,
      duration: TarteelTokens.motion,
      curve: TarteelTokens.motionCurve,
    );
  }

  @override
  void dispose() {
    _versePlayer?.currentAyah.removeListener(_onAyahChanged);
    // مفيش dispose للمشغّل: ملك التطبيق، والتشغيل بيكمل بعد الصفحة.
    _controller.dispose();
    super.dispose();
  }

  /// أول صفحة مصحف فيها السورة — عليها بتتحفظ العلامة المرجعية.
  Future<int?> _firstPageOfSurah() async {
    var pages = _pages;
    if (pages == null) {
      try {
        pages = await MushafPages.load(mushaf: widget.mushaf);
      } catch (_) {
        return null;
      }
      _pages = pages;
    }
    for (final page in pages.pages) {
      if (page.verses.any((verse) => verse.surah == widget.surah.index)) {
        return page.index;
      }
    }
    return null;
  }

  Future<void> _refreshBookmark() async {
    if (_resolvingBookmark) return;
    _resolvingBookmark = true;
    final page = await _firstPageOfSurah();
    _resolvingBookmark = false;
    if (!mounted || page == null) return;
    final value = await MushafPosition.isBookmarked(page);
    if (!mounted) return;
    setState(() => _bookmarked = value);
  }

  Future<void> _toggleBookmark() async {
    final page = await _firstPageOfSurah();
    if (!mounted) return;
    if (page == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('تعذّر تحديد صفحة السورة، فما اتحفظتش العلامة'),
        duration: Duration(seconds: 3),
      ));
      return;
    }
    final added = await MushafPosition.toggleBookmark(page);
    if (!mounted) return;
    setState(() => _bookmarked = added);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(added
          ? 'سورة ${widget.surah.name} بقت في العلامات (صفحة ${arabicDigits(page)})'
          : 'شيلنا سورة ${widget.surah.name} من العلامات'),
      duration: const Duration(seconds: 2),
    ));
  }

  void _changeScale(double delta) {
    final next = (_scale + delta)
        .clamp(MushafPosition.minScale, MushafPosition.maxScale);
    setState(() => _scale = next);
    MushafPosition.saveFontScale(next);
  }

  String _surahText() {
    final buffer = StringBuffer();
    for (final verse in _verses) {
      buffer.write('${verse.uthmani} ﴿${arabicDigits(verse.ayah)}﴾ ');
    }
    return buffer.toString().trim();
  }

  Future<void> _copySurah() async {
    final text = _surahText();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('اتنسخ نص سورة ${widget.surah.name}'),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _shareSurah() async {
    final text = _surahText();
    if (text.isEmpty) return;
    await SharePlus.instance.share(ShareParams(
      text: 'سورة ${widget.surah.name}\n\n$text',
    ));
  }

  void _openTafsir() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => TafsirSheet(
        verses: _verses,
        mushaf: widget.mushaf,
      ),
    );
  }

  /// الدوس على آية يفتح إجراءاتها (تفسير · نسخ · مشاركة · حفظ، وتشغيل الآية
  /// لما الصوت يبقى متوصل).
  /// خيارات الآية: نفس بطاقة الصفحات المثبّتة على الآية (§١٩٫٥) — سلوك
  /// واحد للسطحين، مش قائمة في شاشة وبطاقة في شاشة.
  Future<void> _openVerseActions(QuranVerse verse) async {
    final anchor = _anchorFor(verse.ayah);
    final option = await showVerseOptionsCard(context, anchor: anchor);
    if (!mounted || option == null) return;
    switch (option) {
      case VerseOption.play:
        await _playAyah(verse.ayah);
      case VerseOption.tafsir:
        openVerseTafsirSheet(context, verse: verse, mushaf: widget.mushaf);
      case VerseOption.copy:
        await copyVerseToClipboard(context,
            verse: verse, surahName: widget.surah.name);
      case VerseOption.share:
        final choice = await showVerseShareChoiceCard(context, anchor: anchor);
        if (!mounted || choice == null) return;
        if (choice == VerseShareChoice.text) {
          await shareVerseText(verse: verse, surahName: widget.surah.name);
        } else {
          await shareVerseAsImage(
            verse: verse,
            surahName: widget.surah.name,
            palette: context.tarteelPalette,
          );
        }
      case VerseOption.save:
        await toggleVerseSaved(context, verse: verse);
      case VerseOption.translate:
        await TranslationVersePage.open(context,
            verse: verse, surahName: widget.surah.name);
    }
  }

  /// مكان خلية الآية على الشاشة (البطاقة بتتثبّت تحتها).
  Rect? _anchorFor(int ayah) {
    final render = _verseKeys[ayah]?.currentContext?.findRenderObject();
    if (render is! RenderBox || !render.hasSize) return null;
    return render.localToGlobal(Offset.zero) & render.size;
  }

  /// المشغّل الوحيد على مستوى التطبيق — مش واحد لكل صفحة.
  ///
  /// الصفحة بتضيف مستمعاتها وبتشيلها في `dispose`، لكن **مش بتعمل dispose
  /// للمشغّل**: لو عملت، التكرار والتشغيل بيموتوا مع الصفحة، والإشعار بيبقى
  /// بيتحكم في حاجة مش موجودة.
  VersePlayer _ensureVersePlayer() {
    final player = getIt<VersePlayerService>().player;
    player.wordByWord = _wordByWord;
    if (_versePlayer == null) {
      player.currentAyah.addListener(_onAyahChanged);
      _versePlayer = player;
    }
    return player;
  }

  /// التكرار المضبوط حاليًا من غير أي أثر جانبي: `_ensureVersePlayer` بيشترك
  /// في حالة التشغيل ويسجّل المشغّل، والقائمة مش محتاجة ده لمجرد إنها تعرف
  /// الرقم. لو الخدمة مش مسجّلة (اختبار صفحة لوحدها) الرقم ٠.
  int _currentRepeatTimes() {
    final player = _versePlayer ??
        (getIt.isRegistered<VersePlayerService>()
            ? getIt<VersePlayerService>().player
            : null);
    return player?.repeatTimes ?? 0;
  }

  void _onAyahChanged() {
    final ayah = _versePlayer?.currentAyah.value;
    if (!mounted) return;
    setState(() => _playingAyah = ayah);
    if (ayah != null) _revealAyah(ayah);
  }

  void _revealAyah(int ayah) {
    final key = _verseKeys[ayah];
    final target = key?.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.25,
      duration: TarteelTokens.motion,
      curve: TarteelTokens.motionCurve,
    );
  }

  Future<void> _playAyah(int ayah) async {
    final player = _ensureVersePlayer();
    final verses = _verses;
    final ok = await player.playFrom(
      surah: widget.surah.index,
      ayah: ayah,
      lastAyah: verses.isEmpty ? ayah : verses.last.ayah,
      surahName: widget.surah.name,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('الآية دي مش متاحة للقارئ ده، جرّب قارئ تاني من الإعدادات'),
        duration: Duration(seconds: 3),
      ));
    }
  }

  Future<void> _stopVersePlayback() async {
    await _versePlayer?.stop();
    if (!mounted) return;
    setState(() => _playingAyah = null);
  }

  /// يظهر/يخفي ترجمة الآيات. أول مرة بيحمّل ترجمة السورة ويتخزنها.
  Future<void> _toggleTranslation() async {
    if (_showTranslation) {
      setState(() => _showTranslation = false);
      return;
    }
    setState(() => _showTranslation = true);
    if (_translation != null) return;
    // مضمّنة في التطبيق: مفيش شبكة، ومفيش حالة «جرّب وانت متصل».
    try {
      final key = await selectedTranslationKey();
      final verses = <int, TranslatedVerse>{};
      if (isRemoteTranslation(key)) {
        // العربي (المختصر في التفسير) بيتنزّل: ملف السورة كله في طلب واحد.
        final all = await _translationSource.surahTexts(widget.surah.index);
        if (all != null) verses.addAll(all);
      } else {
        for (final verse in _verses) {
          final translated = await _translationSource.verse(
              key, widget.surah.index, verse.ayah);
          if (translated != null) verses[verse.ayah] = translated;
        }
      }
      if (!mounted) return;
      setState(() => _translation = verses);
      // العربي بيتنزّل أول مرة: لو الشبكة وقعت، ما نسيبش المستخدم قدام
      // صفحة فاضية من غير كلمة. الترجمة المحزومة مش بتوصل هنا أصلًا.
      if (verses.isEmpty && isRemoteTranslation(key)) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('التفسير محتاج إنترنت أول مرة، وبعدها بيتخزّن على الجهاز'),
          duration: Duration(seconds: 3),
        ));
        setState(() => _showTranslation = false);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _showTranslation = false);
    }
  }

  /// ترجمة آية واحدة لو الترجمة ظاهرة ومتاحة.
  String? _translationFor(int ayah) {
    if (!_showTranslation) return null;
    return _translation?[ayah]?.text;
  }

  /// تكرار الآية اللي بتتقرا (أو اللي هتتشغّل بعد كده).
  void _setRepeat(int times) {
    _ensureVersePlayer().setRepeat(times);
    final label = switch (times) {
      0 => 'اتوقف تكرار الآية',
      -1 => 'الآية هتتكرر بلا نهاية',
      _ => 'الآية هتتكرر ${arabicDigits(times)} مرات',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(label),
      duration: const Duration(seconds: 2),
    ));
  }

  /// قائمة خيارات السورة كـBottom Sheet بنفس ستايل شيت الآية.
  ///
  /// كانت PopupMenuButton عايمة فوق النص وبحدود فاتحة ومش متعلقة بالزرار.
  void _showSurahMenu() {
    final colors = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      builder: (sheetContext) {
        void pick(String value) {
          Navigator.of(sheetContext).pop();
          _onMenu(value);
        }

        // التكرار الحالي: القائمة لازم تقول إيه المضبوط دلوقتي، زي شيت
        // المشغّل (`_pickRepeat`) اللي بيحطّ علامة على الخيار الحالي. من غير
        // كده المستخدم بيفتح القائمة مرتين ليعرف هو ضابط إيه.
        final currentRepeat = _currentRepeatTimes();

        Widget tile(String label, IconData icon, String value,
                {bool selected = false}) =>
            ListTile(
              leading: Icon(icon, color: colors.primary),
              title: Text(
                label,
                // اللون + علامة الصح بس، من غير تخانة: الوزن w700 كبّر
                // ارتفاع السطر ودفع آخر بند في الشيت لـ٨١٦ على ٨٤٤ (الحد
                // المسموح ٨١٢) — قياس من الاختبار، فالعلامة كفاية.
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  color: selected ? colors.primary : colors.onSurface,
                ),
              ),
              trailing: selected
                  ? Icon(Icons.check, color: colors.primary)
                  : null,
              onTap: () => pick(value),
            );

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      TarteelTokens.spaceLg,
                      TarteelTokens.spaceMd,
                      TarteelTokens.spaceLg,
                      TarteelTokens.spaceSm),
                  child: Text(
                    'خيارات السورة',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.primary,
                    ),
                  ),
                ),
                tile('تكبير الخط', Icons.text_increase, 'zoomIn'),
                tile('تصغير الخط', Icons.text_decrease, 'zoomOut'),
                tile('نسخ نص السورة', Icons.copy_all, 'copy'),
                tile('مشاركة السورة', Icons.share, 'share'),
                tile(_showTranslation ? 'إخفاء الترجمة' : 'عرض الترجمة',
                    Icons.translate, 'translation'),
                Divider(color: colors.outlineVariant),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                      TarteelTokens.spaceLg,
                      TarteelTokens.spaceSm,
                      TarteelTokens.spaceLg,
                      TarteelTokens.spaceXs),
                  child: Text(
                    'تكرار الآية',
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.primary,
                    ),
                  ),
                ),
                tile('تكرار الآية ٣ مرات', Icons.repeat, 'repeat3',
                    selected: currentRepeat == 3),
                tile('تكرار الآية ٥ مرات', Icons.repeat, 'repeat5',
                    selected: currentRepeat == 5),
                tile('تكرار الآية ١٠ مرات', Icons.repeat, 'repeat10',
                    selected: currentRepeat == 10),
                tile('تكرار الآية بلا نهاية', Icons.all_inclusive, 'repeatAll',
                    selected: currentRepeat < 0),
                tile('إيقاف تكرار الآية', Icons.repeat_on, 'repeatOff',
                    selected: currentRepeat == 0),
                // هامش تحت آخر سطر بدل ما يلزق في حد الشاشة.
                const SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  void _onMenu(String value) {
    switch (value) {
      case 'zoomIn':
        _changeScale(0.1);
      case 'zoomOut':
        _changeScale(-0.1);
      case 'copy':
        _copySurah();
      case 'share':
        _shareSurah();
      case 'repeat3':
        _setRepeat(3);
      case 'repeat5':
        _setRepeat(5);
      case 'repeat10':
        _setRepeat(10);
      case 'repeatAll':
        _setRepeat(-1);
      case 'repeatOff':
        _setRepeat(0);
      case 'translation':
        _toggleTranslation();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final verses = _verses;
    final fontSize = _baseFontSize * _scale;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(widget.surah.name),
        centerTitle: true,
        actions: [
          if (_versePlaybackEnabled)
            IconButton(
              tooltip: _playingAyah == null ? 'تشغيل آية-آية' : 'إيقاف التشغيل',
              icon: Icon(_playingAyah == null
                  ? Icons.play_circle_outline
                  : Icons.stop_circle_outlined),
              onPressed: () => _playingAyah == null
                  ? _playAyah(widget.focusAyah ?? 1)
                  : _stopVersePlayback(),
            ),
          // رجوع لعرض الصفحات — الشاشة دي بتتفتح من رأس صفحة المصحف،
          // والزرار ده بيقفل الدايرة في الاتجاه التاني.
          IconButton(
            tooltip: 'عرض الصفحات',
            icon: const Icon(Icons.auto_stories_outlined),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          IconButton(
            tooltip: 'التفسير',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: _openTafsir,
          ),
          IconButton(
            tooltip: _bookmarked ? 'شيل العلامة' : 'علامة مرجعية',
            icon: Icon(_bookmarked ? Icons.bookmark : Icons.bookmark_border),
            onPressed: _toggleBookmark,
          ),
          IconButton(
            tooltip: 'خيارات السورة',
            icon: const Icon(Icons.more_vert),
            onPressed: _showSurahMenu,
          ),
        ],
      ),
      // تمرير واحد يبني كل الآيات فورًا حتى يمكن القفز إلى آية من نتيجة بحث
      // (القائمة الكسولة لا تبني الآية البعيدة فلا يصلح معها ensureVisible).
      body: SingleChildScrollView(
        controller: _controller,
        padding: EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceLg,
          // المسافة السفلية من هندسة الشريط والمشغّل، مش رقم مكتوب:
          // المشغّل قاعد على ١٠٨ من تحت وارتفاعه ٦٢، فحرفه العلوي على ٦٧٤
          // في شاشة ٨٤٤ — أي مسافة أقل من ١٨٢ بتسيب آخر سطر وراه، وده بيحصل
          // بالظبط في ترجمة ٢:٢٨٢.
          ReadingPlayerCard.contentBottomPadding(
            context,
            playerVisible: _playingAyah != null,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SurahHeader(surah: widget.surah),
            if (widget.surah.basmala != null) ...[
              const SizedBox(height: TarteelTokens.spaceMd),
              Text(
                widget.surah.basmala!,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: fontSize,
                  height: 1.9,
                  color: colors.primary,
                ),
              ),
            ],
            const SizedBox(height: TarteelTokens.spaceLg),
            for (final verse in verses)
              KeyedSubtree(
                key: verse.ayah == widget.focusAyah ? _focusKey : null,
                child: VerseCell(
                  verse: verse,
                  fontSize: fontSize,
                  key: _verseKeys.putIfAbsent(verse.ayah, () => GlobalKey()),
                  highlighted: verse.ayah == widget.focusAyah ||
                      verse.ayah == _playingAyah,
                  highlightStyle: _highlightStyle,
                  translation: _translationFor(verse.ayah),
                  onTap: () => _openVerseActions(verse),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SurahHeader extends StatelessWidget {
  const _SurahHeader({required this.surah});

  final QuranSurah surah;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceMd,
        vertical: TarteelTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: 0.10),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            surah.revelationType == 'Meccan' ? 'مكية' : 'مدنية',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            ayahCountLabel(surah.ayahCount),
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

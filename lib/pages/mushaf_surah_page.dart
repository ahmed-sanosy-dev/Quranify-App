import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/mushaf_position.dart';
import 'package:quran_fi/services/quran_repository.dart';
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
    if (!mounted) return;
    setState(() => _scale = scale);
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
    final next =
        (_scale + delta).clamp(MushafPosition.minScale, MushafPosition.maxScale);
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
          PopupMenuButton<String>(
            tooltip: 'خيارات السورة',
            onSelected: _onMenu,
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'zoomIn', child: Text('تكبير الخط')),
              PopupMenuItem(value: 'zoomOut', child: Text('تصغير الخط')),
              PopupMenuItem(value: 'copy', child: Text('نسخ نص السورة')),
              PopupMenuItem(value: 'share', child: Text('مشاركة السورة')),
            ],
          ),
        ],
      ),
      // تمرير واحد يبني كل الآيات فورًا حتى يمكن القفز إلى آية من نتيجة بحث
      // (القائمة الكسولة لا تبني الآية البعيدة فلا يصلح معها ensureVisible).
      body: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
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
                child: _VerseBlock(
                  verse: verse,
                  fontSize: fontSize,
                  highlighted: verse.ayah == widget.focusAyah,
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

class _VerseBlock extends StatelessWidget {
  const _VerseBlock({
    required this.verse,
    this.fontSize = 22,
    this.highlighted = false,
  });

  final QuranVerse verse;
  final double fontSize;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
      padding: highlighted
          ? const EdgeInsets.all(TarteelTokens.spaceSm)
          : EdgeInsets.zero,
      decoration: highlighted
          ? BoxDecoration(
              color: Color.alphaBlend(
                colors.primary.withValues(alpha: 0.16),
                colors.surface,
              ),
              borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              verse.uthmani,
              textAlign: TextAlign.justify,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: fontSize,
                height: 1.95,
                color: colors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: TarteelTokens.spaceSm),
          // رقم الآية في نهاية الآية نفسها كما في المصحف، فلا يبقى سطر فارغ.
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: colors.primary.withValues(alpha: 0.55)),
            ),
            child: Text(
              arabicDigits(verse.ayah),
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

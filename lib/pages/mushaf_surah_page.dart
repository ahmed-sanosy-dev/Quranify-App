import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة قراءة سورة: النص العثماني كاملًا مع أرقام الآيات.
class MushafSurahPage extends StatefulWidget {
  const MushafSurahPage({
    super.key,
    required this.mushaf,
    required this.surah,
    this.focusAyah,
  });

  final QuranMushaf mushaf;
  final QuranSurah surah;

  /// آية تُفتح الشاشة عندها (قادمة من نتائج البحث).
  final int? focusAyah;

  @override
  State<MushafSurahPage> createState() => _MushafSurahPageState();
}

class _MushafSurahPageState extends State<MushafSurahPage> {
  final ScrollController _controller = ScrollController();
  final GlobalKey _focusKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.focusAyah != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealFocus());
    }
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final verses = widget.mushaf.versesOf(widget.surah.index);

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(widget.surah.name),
        centerTitle: true,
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
                fontSize: 22,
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
  const _VerseBlock({required this.verse, this.highlighted = false});

  final QuranVerse verse;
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
                fontSize: 22,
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

import 'package:flutter/material.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة قراءة سورة: النص العثماني كاملًا مع أرقام الآيات.
class MushafSurahPage extends StatelessWidget {
  const MushafSurahPage({
    super.key,
    required this.mushaf,
    required this.surah,
  });

  final QuranMushaf mushaf;
  final QuranSurah surah;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final verses = mushaf.versesOf(surah.index);

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(surah.name),
        centerTitle: true,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
        ),
        itemCount: verses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              children: [
                _SurahHeader(surah: surah),
                if (surah.basmala != null) ...[
                  const SizedBox(height: TarteelTokens.spaceMd),
                  Text(
                    surah.basmala!,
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
              ],
            );
          }
          final verse = verses[index - 1];
          return _VerseBlock(verse: verse);
        },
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
            '${surah.ayahCount} آية',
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
  const _VerseBlock({required this.verse});

  final QuranVerse verse;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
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
              '${verse.ayah}',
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

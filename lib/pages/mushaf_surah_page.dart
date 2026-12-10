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
          return Padding(
            padding: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
            child: _VerseBlock(verse: verse),
          );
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
        color: colors.primaryContainer.withValues(alpha: 0.35),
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
              color: colors.outline,
            ),
          ),
          Text(
            '${surah.ayahCount} آية',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              color: colors.outline,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          verse.uthmani,
          textAlign: TextAlign.justify,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 21,
            height: 2.0,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: TarteelTokens.spaceXs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              border: Border.all(color: colors.primary.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(999),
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
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/tafsir_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// ورقة التفسير: آيات الصفحة، ولكل آية تفسيرها عند الطلب (مصحف بالتفسير).
class TafsirSheet extends StatelessWidget {
  const TafsirSheet({
    super.key,
    required this.verses,
    this.repository,
    this.mushaf,
  });

  final List<QuranVerse> verses;
  final TafsirRepository? repository;

  /// المصحف لاستخراج اسم السورة لكل آية (عيب R1-٦: الورقة كانت بلا اسم سورة).
  final QuranMushaf? mushaf;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final repo = repository ?? TafsirRepository();
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      expand: false,
      builder: (context, controller) => ListView.builder(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceLg,
        ),
        itemCount: verses.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'التفسير',
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'إغلاق',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  TafsirRepository.attribution,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 11,
                    color: colors.outline,
                  ),
                ),
                const SizedBox(height: TarteelTokens.spaceSm),
              ],
            );
          }
          final verse = verses[index - 1];
          return _VerseTafsir(
            verse: verse,
            repository: repo,
            surahName: mushaf?.surah(verse.surah)?.name,
          );
        },
      ),
    );
  }
}

class _VerseTafsir extends StatefulWidget {
  const _VerseTafsir({
    required this.verse,
    required this.repository,
    this.surahName,
  });

  final QuranVerse verse;
  final TafsirRepository repository;
  final String? surahName;

  @override
  State<_VerseTafsir> createState() => _VerseTafsirState();
}

class _VerseTafsirState extends State<_VerseTafsir> {
  late final Future<String?> _future = widget.repository
      .tafsirFor(widget.verse.surah, widget.verse.ayah);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.surahName == null
                ? '﴿${arabicDigits(widget.verse.ayah)}﴾'
                : 'سورة ${widget.surahName} · آية ${arabicDigits(widget.verse.ayah)}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 15,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: 4),
          FutureBuilder<String?>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                );
              }
              final text = snapshot.data;
              return Text(
                text ?? 'التفسير غير متاح دلوقتي — يتنزّل أول ما يبقى فيه إنترنت.',
                textAlign: TextAlign.justify,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  height: 1.8,
                  color: text == null ? colors.outline : colors.onSurface,
                ),
              );
            },
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          Divider(height: 1, color: colors.outlineVariant),
        ],
      ),
    );
  }
}

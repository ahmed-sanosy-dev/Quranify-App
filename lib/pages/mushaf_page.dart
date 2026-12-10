import 'package:flutter/material.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// فهرس المصحف النصي: ١١٤ سورة من نص تنزيل، مع بحث بالاسم.
class MushafPage extends StatefulWidget {
  const MushafPage({super.key, this.repository = const QuranRepository()});

  final QuranRepository repository;

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  QuranMushaf? _mushaf;
  Object? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final mushaf = await widget.repository.load();
      if (!mounted) return;
      setState(() => _mushaf = mushaf);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  List<QuranSurah> _filtered(QuranMushaf mushaf) {
    final q = _query.trim();
    if (q.isEmpty) return mushaf.surahs;
    return mushaf.surahs
        .where((s) =>
            s.name.contains(q) ||
            s.transliteration.toLowerCase().contains(q.toLowerCase()) ||
            s.index.toString() == q)
        .toList();
  }

  void _open(QuranMushaf mushaf, QuranSurah surah) {
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        transitionDuration: TarteelTokens.motion,
        reverseTransitionDuration: TarteelTokens.motion,
        pageBuilder: (context, animation, secondaryAnimation) =>
            MushafSurahPage(mushaf: mushaf, surah: surah),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: TarteelTokens.motionCurve,
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mushaf = _mushaf;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('المصحف')),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(TarteelTokens.spaceLg),
                child: Text(
                  'تعذّر تحميل نص المصحف',
                  style: TextStyle(color: colors.error),
                ),
              ),
            )
          : mushaf == null
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        TarteelTokens.spaceLg,
                        TarteelTokens.spaceSm,
                        TarteelTokens.spaceLg,
                        TarteelTokens.spaceSm,
                      ),
                      child: TextField(
                        onChanged: (value) => setState(() => _query = value),
                        textInputAction: TextInputAction.search,
                        style: TextStyle(color: colors.onSurface),
                        decoration: InputDecoration(
                          hintText: 'ابحث باسم السورة أو رقمها',
                          hintStyle: TextStyle(
                            color: colors.outline,
                            fontFamily: TarteelTokens.bodyFontFamily,
                          ),
                          prefixIcon: Icon(Icons.search, color: colors.outline),
                          filled: true,
                          fillColor: colors.surfaceContainerHighest,
                          border: OutlineInputBorder(
                            borderRadius:
                                BorderRadius.circular(TarteelTokens.radiusMd),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          TarteelTokens.spaceLg,
                          0,
                          TarteelTokens.spaceLg,
                          TarteelTokens.spaceXl,
                        ),
                        itemCount: _filtered(mushaf).length,
                        separatorBuilder: (_, __) => const SizedBox(
                          height: TarteelTokens.spaceXs,
                        ),
                        itemBuilder: (context, index) {
                          final surah = _filtered(mushaf)[index];
                          return _SurahRow(
                            surah: surah,
                            onTap: () => _open(mushaf, surah),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.surah, required this.onTap});

  final QuranSurah surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      // تدرّج خفيف من اللون الأساسي فوق السطح: البطاقة كانت بلون مليء فضعف
      // تباين النص فوقها (ملاحظة على أول صورة، ١٠ ديسمبر).
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: 0.10),
        colors.surface,
      ),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TarteelTokens.spaceMd,
            vertical: TarteelTokens.spaceSm,
          ),
          child: Row(
            children: [
              _AyahBadge(text: '${surah.index}'),
              const SizedBox(width: TarteelTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah.name,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      '${surah.transliteration} · ${surah.revelationType == 'Meccan' ? 'مكية' : 'مدنية'}',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        color: colors.outline,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${surah.ayahCount} آية',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 13,
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AyahBadge extends StatelessWidget {
  const _AyahBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.primary.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colors.primary,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة الأذكار: أقسام المستودع المعتمد، وبحث داخلها.
///
/// المصدر: SakinaDevGroup (CC BY 4.0)، والنصوص تُعرض كما هي بلا تعديل.
/// عناوين الأقسام معرَّبة بترجمة أمينة للمعنى، واسم القسم الأصلي يبقى تحتها
/// سطرًا صغيرًا للإسناد (قرار أحمد، ١٠ ديسمبر ٢٠٢٦).
class AzkarPage extends StatefulWidget {
  const AzkarPage({super.key, this.repository = const AzkarRepository()});

  final AzkarRepository repository;

  @override
  State<AzkarPage> createState() => _AzkarPageState();
}

class _AzkarPageState extends State<AzkarPage> {
  List<AzkarSection>? _sections;
  Object? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final sections = await widget.repository.load();
      if (!mounted) return;
      setState(() => _sections = sections);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  List<AzkarSection> _filtered(List<AzkarSection> sections) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return sections;
    return sections.where((section) {
      if (section.arabicTitle.contains(_query.trim())) return true;
      if (section.title.toLowerCase().contains(q)) return true;
      return section.items.any((item) =>
          item.arabic.contains(_query.trim()) ||
          item.transliteration.toLowerCase().contains(q) ||
          item.translation.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final sections = _sections;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('الأذكار')),
      body: _error != null
          ? Center(
              child: Text(
                'تعذّر تحميل الأذكار',
                style: TextStyle(color: colors.error),
              ),
            )
          : sections == null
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
                        style: TextStyle(color: colors.onSurface),
                        decoration: InputDecoration(
                          hintText: 'ابحث في الأذكار',
                          hintStyle: TextStyle(
                            color: colors.outline,
                            fontFamily: TarteelTokens.bodyFontFamily,
                          ),
                          prefixIcon: Icon(Icons.search, color: colors.outline),
                          filled: true,
                          fillColor: Color.alphaBlend(
                            colors.primary.withValues(alpha: 0.08),
                            colors.surface,
                          ),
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
                        itemCount: _filtered(sections).length + 1,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: TarteelTokens.spaceXs),
                        itemBuilder: (context, index) {
                          final list = _filtered(sections);
                          if (index == list.length) {
                            return const _Credit();
                          }
                          final section = list[index];
                          return _SectionRow(
                            section: section,
                            onTap: () => Navigator.push(
                              context,
                              PageRouteBuilder<void>(
                                transitionDuration: TarteelTokens.motion,
                                reverseTransitionDuration: TarteelTokens.motion,
                                pageBuilder: (context, animation,
                                        secondaryAnimation) =>
                                    AzkarSectionPage(section: section),
                                transitionsBuilder: (context, animation,
                                        secondaryAnimation, child) =>
                                    FadeTransition(
                                  opacity: CurvedAnimation(
                                    parent: animation,
                                    curve: TarteelTokens.motionCurve,
                                  ),
                                  child: child,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}

/// شاشة قسم واحد: كل ذكر بنصه العربي ونقله وترجمته.
class AzkarSectionPage extends StatelessWidget {
  const AzkarSectionPage({super.key, required this.section});

  final AzkarSection section;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = section.items.where((item) => item.arabic.isNotEmpty).toList();

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: Text(section.displayTitle)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (section.arabicTitle.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
                child: Text(
                  section.title,
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 11,
                    height: 1.5,
                    color: colors.outline,
                  ),
                ),
              ),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
                child: _ZikrCard(item: items[i], index: i + 1),
              ),
          ],
        ),
      ),
    );
  }
}

class _ZikrCard extends StatelessWidget {
  const _ZikrCard({required this.item, required this.index});

  final AzkarItem item;
  final int index;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: 0.10),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border:
                      Border.all(color: colors.primary.withValues(alpha: 0.5)),
                ),
                child: Text(
                  arabicDigits(index),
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
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            item.arabic,
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 20,
              height: 1.9,
              color: colors.onSurface,
            ),
          ),
          if (item.transliteration.isNotEmpty) ...[
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              item.transliteration,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 13,
                height: 1.6,
                color: colors.primary,
              ),
            ),
          ],
          if (item.translation.isNotEmpty) ...[
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              item.translation,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 13,
                height: 1.7,
                color: colors.onSurface.withValues(alpha: 0.78),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({required this.section, required this.onTap});

  final AzkarSection section;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final withText = section.items.where((i) => i.arabic.isNotEmpty).length;
    return Material(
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
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      section.displayTitle,
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    if (section.arabicTitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        section.title,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontFamily: TarteelTokens.bodyFontFamily,
                          fontSize: 10,
                          height: 1.4,
                          color: colors.outline,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: TarteelTokens.spaceSm),
              Text(
                zikrCountLabel(withText),
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Credit extends StatelessWidget {
  const _Credit();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: TarteelTokens.spaceLg),
      child: Text(
        'Duas & Azkar with Translation and Transliteration, SAKINA DevGroup (CC BY 4.0)',
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 11,
          height: 1.5,
          color: colors.outline,
        ),
      ),
    );
  }
}

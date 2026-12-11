import 'package:flutter/material.dart';
import 'package:quran_fi/services/arabic_bidi.dart';
import 'package:quran_fi/services/arabic_search.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/azkar_progress.dart';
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
      // عيب R4-٥ (١١ ديسمبر ٢٠٢٦): ٢٢ قسم من ١٣٤ في المصدر كل أحذيتهم بلا
      // نص عربي (٤٩ ذكرًا، الحقل `arabic` فاضي في المصدر نفسه، ومفيش نسخة
      // عربية للمشروع). الأقسام دي كانت بتفتح شاشة فاضية وبتتعرض «٠ ذكرًا»،
      // فبتتشال من القائمة. الأقسام اللي فيها نص جزئي بتفضل ظاهرة.
      setState(() => _sections = sections
          .where((section) =>
              section.items.any((item) => item.arabic.trim().isNotEmpty))
          .toList());
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  List<AzkarSection> _filtered(List<AzkarSection> sections) {
    final raw = _query.trim();
    final q = raw.toLowerCase();
    if (q.isEmpty) return sections;
    // عيب R4-٤ (١١ ديسمبر ٢٠٢٦): البحث كان `contains` على النص الخام، فكلمة
    // «اللهم» بلا تشكيل ما كانتش بتلاقي «اللَّهُمَّ». بقى بيتطبع النص والبحث
    // (تشكيل + همزات + ة/ه + أرقام) قبل المقارنة.
    return sections.where((section) {
      if (arabicContains(section.arabicTitle, raw)) return true;
      if (arabicContains(section.title, raw)) return true;
      if (section.title.toLowerCase().contains(q)) return true;
      return section.items.any((item) =>
          arabicContains(item.arabic, raw) ||
          arabicContains(item.transliteration, raw) ||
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
                      child: _filtered(sections).isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(
                                    TarteelTokens.spaceXl),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.search_off,
                                        size: 32, color: colors.outline),
                                    const SizedBox(
                                        height: TarteelTokens.spaceSm),
                                    Text(
                                      'مفيش نتايج',
                                      style: TextStyle(
                                        fontFamily:
                                            TarteelTokens.bodyFontFamily,
                                        fontSize: 15,
                                        color: colors.onSurface,
                                      ),
                                    ),
                                    const SizedBox(
                                        height: TarteelTokens.spaceXs),
                                    Text(
                                      'جرّب كلمة تانية أو امسح البحث',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily:
                                            TarteelTokens.bodyFontFamily,
                                        fontSize: 12,
                                        color: colors.outline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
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

/// شاشة قسم واحد: كل ذكر بنصه العربي ونقله وترجمته، مع عدّاد لكل ذكر
/// وعلامة «تم» تُحفظ محليًا (طلب أحمد، ١٠ ديسمبر ٢٠٢٦).
class AzkarSectionPage extends StatefulWidget {
  const AzkarSectionPage({super.key, required this.section, this.progress});

  final AzkarSection section;

  /// يُمرَّر في الاختبارات؛ في التطبيق يُقرأ من التخزين المحلي.
  final AzkarProgress? progress;

  @override
  State<AzkarSectionPage> createState() => _AzkarSectionPageState();
}

class _AzkarSectionPageState extends State<AzkarSectionPage> {
  AzkarProgress? _progress;

  @override
  void initState() {
    super.initState();
    if (widget.progress != null) {
      _progress = widget.progress;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final progress = await AzkarProgress.load();
    if (!mounted) return;
    setState(() => _progress = progress);
  }

  Future<void> _increment(int position) async {
    final progress = _progress;
    if (progress == null) return;
    await progress.increment(widget.section.id, position);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _decrement(int position) async {
    final progress = _progress;
    if (progress == null) return;
    await progress.decrement(widget.section.id, position);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _resetZikr(int position) async {
    final progress = _progress;
    if (progress == null) return;
    await progress.resetZikr(widget.section.id, position);
    if (!mounted) return;
    setState(() {});
  }

  /// تصفير القسم كله بعد تأكيد: المستخدم بيعمل كده أول اليوم، والضغطة
  /// الغلط بتمسح عدّادات كل الأذكار.
  Future<void> _resetSection() async {
    final progress = _progress;
    if (progress == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إعادة ضبط القسم'),
        content: Text(
            'هيتصفّر عدّاد كل أذكار «${widget.section.displayTitle}» وتتشال علامات «تم». '
            'مش هيتأثر أي قسم تاني.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('إعادة الضبط'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await progress.resetSection(widget.section.id);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _toggleDone(int position) async {
    final progress = _progress;
    if (progress == null) return;
    await progress.toggleDone(widget.section.id, position);
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final section = widget.section;
    final items = section.items.where((item) => item.arabic.isNotEmpty).toList();
    final progress = _progress;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(section.displayTitle),
        actions: [
          if (progress != null)
            IconButton(
              onPressed: _resetSection,
              tooltip: 'إعادة ضبط القسم',
              icon: const Icon(Icons.restart_alt),
            ),
        ],
      ),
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
            // اسم القسم الأصلي بالإنجليزية كان سطرًا ظاهرًا تحت العنوان؛
            // اتشال بقرار ١٠ ديسمبر ٢٠٢٦ (العربي أولًا). المصدر موثّق في
            // docs/asset-register.md وشاشة «عن التطبيق».
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
                child: _ZikrCard(
                  item: items[i],
                  index: i + 1,
                  count: progress?.countOf(section.id, i) ?? 0,
                  done: progress?.isDone(section.id, i) ?? false,
                  onIncrement: progress == null ? null : () => _increment(i),
                  onDecrement: progress == null ? null : () => _decrement(i),
                  onReset: progress == null ? null : () => _resetZikr(i),
                  onToggleDone: progress == null ? null : () => _toggleDone(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ZikrCard extends StatefulWidget {
  const _ZikrCard({
    required this.item,
    required this.index,
    this.count = 0,
    this.done = false,
    this.onIncrement,
    this.onDecrement,
    this.onReset,
    this.onToggleDone,
  });

  final AzkarItem item;
  final int index;
  final int count;
  final bool done;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onReset;
  final VoidCallback? onToggleDone;

  @override
  State<_ZikrCard> createState() => _ZikrCardState();
}

class _ZikrCardState extends State<_ZikrCard> {
  /// النقل والترجمة مطويان افتراضيًا: العربي أولًا (قرار ١٠ ديسمبر ٢٠٢٦).
  bool _showTranslation = false;

  /// رمز ﷺ غير موجود في خط النص اللاتيني فيظهر مربعًا فارغًا، فيُستبدل في
  /// النقل والترجمة فقط. النص العربي لا يُمس.
  static const Map<String, String> _latinFallback = <String, String>{
    'ā': 'a', 'ī': 'i', 'ū': 'u', 'ṣ': 's', 'ḍ': 'd', 'ḥ': 'h',
    'ṭ': 't', 'ẓ': 'z', 'Ṣ': 'S', 'Ḍ': 'D', 'Ḥ': 'H', 'Ṭ': 'T',
    'Ẓ': 'Z', 'Ā': 'A', 'Ī': 'I', 'Ū': 'U', 'ʿ': "'", 'ʾ': "'",
    '’': "'", '‘': "'", '“': '"', '”': '"', '–': '-', '—': '-',
  };

  static String latin(String text) {
    var out = text
        .replaceAll('\uFD3E\uFDFA\uFD3F', '(peace be upon him)')
        .replaceAll('\uFDFA', '(peace be upon him)')
        .replaceAll('\uFD3E', '')
        .replaceAll('\uFD3F', '');
    _latinFallback.forEach((from, to) => out = out.replaceAll(from, to));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final index = widget.index;
    final count = widget.count;
    final done = widget.done;
    final onIncrement = widget.onIncrement;
    final onDecrement = widget.onDecrement;
    final onReset = widget.onReset;
    final onToggleDone = widget.onToggleDone;
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: done ? 0.04 : 0.10),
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
              const Spacer(),
              if (onIncrement != null)
                _CounterChip(
                  count: count,
                  onTap: onIncrement,
                  onDecrement: onDecrement,
                ),
              if (onReset != null)
                IconButton(
                  onPressed: count == 0 && !done ? null : onReset,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'تصفير هذا الذكر',
                  icon: Icon(
                    Icons.restart_alt,
                    size: 20,
                    color: count == 0 && !done ? colors.outline : colors.primary,
                  ),
                ),
              if (onToggleDone != null) ...[
                const SizedBox(width: TarteelTokens.spaceXs),
                IconButton(
                  onPressed: onToggleDone,
                  visualDensity: VisualDensity.compact,
                  tooltip: done ? 'إلغاء علامة تم' : 'تم القراءة',
                  icon: Icon(
                    done ? Icons.check_circle : Icons.check_circle_outline,
                    size: 22,
                    color: done ? colors.primary : colors.outline,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            // مراجع الآيات معزولة اتجاهيًا وقت العرض فقط (النص المخزَّن كما هو).
            isolateVerseReferences(item.arabic),
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 20,
              height: 1.9,
              color: colors.onSurface,
            ),
          ),
          if (item.transliteration.isNotEmpty || item.translation.isNotEmpty) ...[
            const SizedBox(height: TarteelTokens.spaceXs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _showTranslation = !_showTranslation),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: colors.primary,
                ),
                icon: Icon(
                  _showTranslation ? Icons.expand_less : Icons.translate,
                  size: 16,
                ),
                label: Text(
                  _showTranslation ? 'إخفاء الترجمة' : 'الترجمة',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            if (_showTranslation) ...[
              if (item.transliteration.isNotEmpty)
                Text(
                  latin(item.transliteration),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    height: 1.6,
                    color: colors.primary,
                  ),
                ),
              if (item.translation.isNotEmpty) ...[
                const SizedBox(height: TarteelTokens.spaceXs),
                Text(
                  latin(item.translation),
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

/// عدّاد ذكر واحد: يعرض العدد بالأرقام الهندية، والضغط يزيد واحدًا.
class _CounterChip extends StatelessWidget {
  const _CounterChip({
    required this.count,
    required this.onTap,
    this.onDecrement,
  });

  final int count;
  final VoidCallback onTap;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'عدّاد الذكر',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: count > 0 ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
            border: Border.all(color: colors.primary.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // الطرح: ما بينزلش تحت صفر، وبيتقفل وهو على صفر.
              // R4: كان `null` فالضغطة بتعدّي للـInkWell الأب (الزيادة)،
              // فالمستخدم بيدوس «ناقص» على صفر فيلاقي العدّاد زاد. الدالة
              // الفاضية بتستهلك الضغطة بدل ما تسيبها تعدّي.
              Semantics(
                button: true,
                enabled: count > 0,
                label: 'إنقاص العدّاد',
                child: InkResponse(
                  onTap: (count == 0 || onDecrement == null)
                      ? () {}
                      : onDecrement,
                  radius: 16,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      Icons.remove,
                      size: 14,
                      color: count == 0
                          ? colors.outline
                          : colors.primary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Text(
                arabicDigits(count),
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.add, size: 14, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

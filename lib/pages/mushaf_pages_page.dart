import 'dart:async';

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// المصحف بالصفحات: ٦٠٤ صفحة، قلب بالصفحة، وقفز بالصفحة أو بالجزء.
///
/// التقسيم يأتي من `assets/quran/divisions.json` (انظر `MushafPages`)، فحدود
/// الصفحات ليست اجتهادًا: كل صفحة تبدأ من الآية المسجّلة لها في الأصل.
class MushafPagesPage extends StatefulWidget {
  const MushafPagesPage({
    super.key,
    required this.mushaf,
    this.pages,
    this.initialPage = 1,
  });

  final QuranMushaf mushaf;

  /// تقسيم جاهز (للاختبارات)، وإلا يُحمَّل من الأصل.
  final MushafPages? pages;

  final int initialPage;

  @override
  State<MushafPagesPage> createState() => _MushafPagesPageState();
}

class _MushafPagesPageState extends State<MushafPagesPage> {
  late final PageController _controller =
      PageController(initialPage: widget.initialPage - 1);

  MushafPages? _pages;
  Object? _error;
  int _current = 1;

  /// الختمة بتتقدم من الصفحة اللي المستخدم وقف عليها فعلًا (٥ ثوانٍ).
  Timer? _dwellTimer;

  static const Duration kDwell = Duration(seconds: 5);

  @override
  void initState() {
    super.initState();
    _current = widget.initialPage;
    _startDwell(_current);
    if (widget.pages != null) {
      _pages = widget.pages;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final pages = await MushafPages.load(mushaf: widget.mushaf);
      if (!mounted) return;
      setState(() => _pages = pages);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  @override
  void dispose() {
    _dwellTimer?.cancel();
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
  }

  Future<void> _pickPage() async {
    final pages = _pages;
    if (pages == null) return;
    final value = await showDialog<int>(
      context: context,
      builder: (context) => _PageNumberDialog(current: _current),
    );
    if (value != null) _goTo(value);
  }

  Future<void> _pickJuz() async {
    final pages = _pages;
    if (pages == null) return;
    final juz = await showDialog<int>(
      context: context,
      builder: (context) => _JuzPickerDialog(currentJuz: pages.page(_current).juz),
    );
    if (juz != null) {
      final page = pages.juzStarts[juz];
      if (page != null) _goTo(page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pages = _pages;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: Text(
          pages == null ? 'المصحف' : 'المصحف · صفحة ${arabicDigits(_current)}',
        ),
        actions: [
          if (pages != null)
            IconButton(
              tooltip: 'التفسير',
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                backgroundColor: colors.surface,
                builder: (_) =>
                    TafsirSheet(verses: pages.page(_current).verses),
              ),
            ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(TarteelTokens.spaceLg),
                child: Text(
                  'تعذّر تحميل صفحات المصحف',
                  style: TextStyle(color: colors.error),
                ),
              ),
            )
          : pages == null
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Expanded(
                      child: PageView.builder(
                        controller: _controller,
                        itemCount: pages.pages.length,
                        onPageChanged: (index) {
                          setState(() => _current = index + 1);
                          _startDwell(index + 1);
                        },
                        itemBuilder: (context, index) => _PageView(
                          page: pages.pages[index],
                          surahName: pages.surahNameOfPage(index + 1),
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

class _PageView extends StatelessWidget {
  const _PageView({required this.page, this.surahName});

  final MushafPageData page;
  final String? surahName;

  static const double _minFontSize = 11;
  static const double _maxFontSize = 26;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final baseStyle = TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: _maxFontSize,
      height: 1.75,
      color: colors.onSurface,
    );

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
                final fitted = fitMushafFontSize(
                  maxWidth: constraints.maxWidth,
                  maxHeight: constraints.maxHeight,
                  baseStyle: baseStyle,
                  minFontSize: _minFontSize,
                  maxFontSize: _maxFontSize,
                  buildSpans: (size) => _spans(colors, size),
                );
                final text = Text.rich(
                  TextSpan(
                    children: _spans(colors, fitted),
                    style: baseStyle.copyWith(fontSize: fitted),
                  ),
                  textAlign: TextAlign.justify,
                  textDirection: TextDirection.rtl,
                );
                // احتياط أخير: لو أطول صفحة ما دخلتش حتى بأصغر حجم، نسمح
                // بالتمرير بدل ما يتقص نص.
                final needsScroll = fitted <= _minFontSize &&
                    _textHeight(_spans(colors, fitted), baseStyle, fitted,
                            constraints.maxWidth) >
                        constraints.maxHeight;
                return needsScroll
                    ? SingleChildScrollView(child: text)
                    : Align(alignment: Alignment.topCenter, child: text);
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


  double _textHeight(List<InlineSpan> spans, TextStyle baseStyle, double fontSize,
      double maxWidth) {
    final painter = TextPainter(
      text: TextSpan(children: spans, style: baseStyle.copyWith(fontSize: fontSize)),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    )..layout(maxWidth: maxWidth);
    return painter.height;
  }

  /// الآيات متصلة كما في المصحف، وبين كل آية والتالية رقمها بالأرقام العربية.
  List<InlineSpan> _spans(ColorScheme colors, double fontSize) {
    final spans = <InlineSpan>[];
    for (final verse in page.verses) {
      // بلا مسافة قبل الرقم: رقم الآية يلزم آخر كلمة بدل ما ينزل سطر لوحده
      // (كان بيحصل في أطول صفحة، ٥٥٢).
      spans.add(TextSpan(text: verse.uthmani));
      spans.add(TextSpan(
        text: '\u2060\uFD3F${arabicDigits(verse.ayah)}\uFD3E ',
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: fontSize * 0.72,
          color: colors.primary,
        ),
      ));
    }
    return spans;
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
        padding: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceSm,
          vertical: 6,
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
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: Text('الجزء ${arabicDigits(page.juz)}'),
            ),
            Expanded(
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
            TextButton.icon(
              onPressed: onPageTap,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.menu_book_outlined, size: 18),
              label: const Text('صفحة'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageNumberDialog extends StatefulWidget {
  const _PageNumberDialog({required this.current});

  final int current;

  @override
  State<_PageNumberDialog> createState() => _PageNumberDialogState();
}

class _PageNumberDialogState extends State<_PageNumberDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.current}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('اذهب إلى صفحة'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'رقم الصفحة ١ - ٦٠٤'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            final value = int.tryParse(
              _controller.text.replaceAllMapped(
                RegExp(r'[٠-٩]'),
                (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
              ),
            );
            if (value == null) return;
            Navigator.of(context).pop(value);
          },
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
                    borderRadius:
                        BorderRadius.circular(TarteelTokens.radiusMd),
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

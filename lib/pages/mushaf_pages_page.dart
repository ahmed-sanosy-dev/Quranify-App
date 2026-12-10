import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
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

  @override
  void initState() {
    super.initState();
    _current = widget.initialPage;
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
    _controller.dispose();
    super.dispose();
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
                        onPageChanged: (index) =>
                            setState(() => _current = index + 1),
                        itemBuilder: (context, index) =>
                            _PageView(page: pages.pages[index]),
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

class _PageView extends StatelessWidget {
  const _PageView({required this.page});

  final MushafPageData page;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceMd,
        TarteelTokens.spaceSm,
        TarteelTokens.spaceMd,
        TarteelTokens.spaceSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          Text.rich(
            TextSpan(children: _spans(colors)),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 21,
              height: 2.0,
              color: colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  /// الآيات متصلة كما في المصحف، وبين كل آية والتالية رقمها بالأرقام العربية.
  List<TextSpan> _spans(ColorScheme colors) {
    final spans = <TextSpan>[];
    for (final verse in page.verses) {
      spans.add(TextSpan(text: '${verse.uthmani} '));
      spans.add(TextSpan(
        text: '﴿${arabicDigits(verse.ayah)}﴾ ',
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 15,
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: onJuzTap,
              icon: const Icon(Icons.grid_view_rounded, size: 18),
              label: Text('الجزء ${arabicDigits(page.juz)}'),
            ),
            Text(
              'صفحة ${arabicDigits(page.index)}',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 13,
                color: colors.onSurface.withValues(alpha: 0.7),
              ),
            ),
            TextButton.icon(
              onPressed: onPageTap,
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

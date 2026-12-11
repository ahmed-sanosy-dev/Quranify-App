import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة الختمة بإعادة التصميم (docs/plan-v1.0.4.md): مدة بالأيام، ورد يومي
/// بالصفحات، تقدم من الصفحات اللي اتقرأت في المصحف فعلًا، سلسلة أيام، وإعادة
/// توزيع لو فاته يوم. الختمة القديمة (وحدات) بتترحّل تلقائيًا.
class KhatmaPage extends StatefulWidget {
  const KhatmaPage({super.key, this.store, this.now});

  final KhatmaRunsStore? store;
  final DateTime? now;

  @override
  State<KhatmaPage> createState() => _KhatmaPageState();
}

class _KhatmaPageState extends State<KhatmaPage> {
  // R2/C-K1: كانت بتعمل نسخة جديدة من المتجر بدل نسخة التطبيق المفردة،
  // فالصفحة ما كانتش بتشوف اللي بيتكتب من صفحة المصحف.
  late final KhatmaRunsStore _store = widget.store ??
      (getIt.isRegistered<KhatmaRunsStore>()
          ? getIt<KhatmaRunsStore>()
          : KhatmaRunsStore());
  final TextEditingController _customController = TextEditingController();
  bool _ready = false;
  bool _custom = false;
  int _selectedDays = 30;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    await _store.load();
    if (!mounted) return;
    setState(() => _ready = true);
  }

  int get _days {
    if (!_custom) return _selectedDays;
    final parsed = int.tryParse(_customController.text.trim());
    if (parsed == null || parsed < 1) return 0;
    return parsed.clamp(1, 604);
  }

  Future<void> _start() async {
    final days = _days;
    if (days < 1) return;
    await _store.start(totalDays: days, now: _now);
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _readToday(KhatmaRun run) async {
    final mushaf = await const QuranRepository().load();
    final pages = await MushafPages.load(mushaf: mushaf);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MushafPagesPage(
          mushaf: mushaf,
          pages: pages,
          initialPage: run.nextUnreadPage,
        ),
      ),
    );
    // R2/C-K1: بعد الرجوع من المصحف بنعيد تحميل المتجر قبل إعادة الرسم.
    await _store.load();
    if (mounted) setState(() {});
  }

  Future<void> _confirmRestart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ابدأ ختمة جديدة؟'),
        content: const Text('الختمة الحالية بتتقفل وتفضل في السجل.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('ابدأ من جديد'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _store.finish(now: _now);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = _store.active;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('الختمة')),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceLg,
                TarteelTokens.spaceMd,
                TarteelTokens.spaceLg,
                TarteelTokens.spaceXl,
              ),
              children: [
                if (active == null)
                  _CreateSection(
                    selectedDays: _selectedDays,
                    custom: _custom,
                    customController: _customController,
                    days: _days,
                    onPreset: (days) => setState(() {
                      _selectedDays = days;
                      _custom = false;
                    }),
                    onCustom: () => setState(() => _custom = true),
                    onCustomChanged: (_) => setState(() {}),
                    onStart: _start,
                  )
                else
                  _ProgressSection(
                    run: active,
                    now: _now,
                    onRead: () => _readToday(active),
                    onAddPage: () async {
                      await _store.recordPageRead(active.nextUnreadPage,
                          now: _now);
                      if (mounted) setState(() {});
                    },
                    onRemovePage: () async {
                      final pages = active.readPages.toList()..sort();
                      if (pages.isEmpty) return;
                      await _store.unmarkPage(pages.last, now: _now);
                      if (mounted) setState(() {});
                    },
                    onFinish: () async {
                      await _store.finish(now: _now);
                      if (mounted) setState(() {});
                    },
                    onRestart: _confirmRestart,
                  ),
                if (_store.history.isNotEmpty) ...[
                  const SizedBox(height: TarteelTokens.spaceLg),
                  Text(
                    'ختمات منتهية',
                    style: TextStyle(
                      fontFamily: TarteelTokens.headingFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: TarteelTokens.spaceSm),
                  for (final run in _store.history)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.check_circle_outline,
                          color: colors.primary),
                      title: Text(
                          '${arabicDigits(run.pagesRead)} صفحة · ${arabicDigits(run.totalDays)} يومًا'),
                      subtitle: Text(_dateLabel(run.startDate)),
                    ),
                ],
              ],
            ),
    );
  }

  String _dateLabel(DateTime date) =>
      '${arabicDigits(date.day)}/${arabicDigits(date.month)}/${arabicDigits(date.year)}';
}

/// صيغة العدد مع «صفحة»: ١ صفحة، ٢ صفحتان، ٣-١٠ صفحات، ١١+ صفحة.
/// نسخة للاختبار من صيغة عدد الصفحات.
String pagesLabelForTest(int count) => _pagesLabel(count);

String _pagesLabel(int count) {
  // R2: «٢ صفحتان» غلط — واحد واتنين ليهم صيغة بدون رقم.
  if (count == 1) return 'صفحة واحدة';
  if (count == 2) return 'صفحتان';
  final word = count >= 3 && count <= 10 ? 'صفحات' : 'صفحة';
  return '${arabicDigits(count)} $word';
}

/// هل المستخدم كتب رقم أكبر من أقصى مدة مسموحة؟
bool _customDaysClamped(String raw) {
  final parsed = int.tryParse(raw.trim());
  return parsed != null && parsed > KhatmaRun.totalPages;
}

class _CreateSection extends StatelessWidget {
  const _CreateSection({
    required this.selectedDays,
    required this.custom,
    required this.customController,
    required this.days,
    required this.onPreset,
    required this.onCustom,
    required this.onCustomChanged,
    required this.onStart,
  });

  final int selectedDays;
  final bool custom;
  final TextEditingController customController;
  final int days;
  final void Function(int days) onPreset;
  final VoidCallback onCustom;
  final ValueChanged<String> onCustomChanged;
  final Future<void> Function() onStart;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final perDay = days < 1 ? 0 : (KhatmaRun.totalPages / days).ceil();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'مدة الختمة',
          style: TextStyle(
            fontFamily: TarteelTokens.headingFontFamily,
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
        ),
        const SizedBox(height: TarteelTokens.spaceSm),
        Wrap(
          spacing: TarteelTokens.spaceXs,
          runSpacing: TarteelTokens.spaceXs,
          children: [
            for (final preset in KhatmaRunsStore.presetDays)
              ChoiceChip(
                label: Text('${arabicDigits(preset)} يومًا'),
                selected: !custom && selectedDays == preset,
                onSelected: (_) => onPreset(preset),
              ),
            ChoiceChip(
              label: const Text('مخصص'),
              selected: custom,
              onSelected: (_) => onCustom(),
            ),
          ],
        ),
        if (custom) ...[
          const SizedBox(height: TarteelTokens.spaceSm),
          TextField(
            controller: customController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: onCustomChanged,
            decoration: const InputDecoration(
              labelText: 'عدد الأيام',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
        const SizedBox(height: TarteelTokens.spaceMd),
        Container(
          padding: const EdgeInsets.all(TarteelTokens.spaceMd),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.primary.withValues(alpha: 0.10),
              colors.surface,
            ),
            borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
          ),
          child: Text(
            perDay < 1
                ? 'اكتب عدد الأيام الأول'
                : custom && _customDaysClamped(customController.text)
                    // R2/D4: ٩٩٩ كان بيتقص لـ٦٠٤ في السكات.
                    ? 'أقصى مدة ٦٠٤ يوم. وردك: ${_pagesLabel(perDay)} في اليوم'
                    : 'وردك: ${_pagesLabel(perDay)} في اليوم',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 14,
              color: colors.onSurface,
            ),
          ),
        ),
        const SizedBox(height: TarteelTokens.spaceMd),
        FilledButton(
          onPressed: days < 1 ? null : onStart,
          child: const Text('ابدأ الختمة'),
        ),
      ],
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({
    required this.run,
    required this.now,
    required this.onRead,
    required this.onAddPage,
    required this.onRemovePage,
    required this.onFinish,
    required this.onRestart,
  });

  final KhatmaRun run;
  final DateTime now;
  final Future<void> Function() onRead;
  final Future<void> Function() onAddPage;
  final Future<void> Function() onRemovePage;
  final Future<void> Function() onFinish;
  final Future<void> Function() onRestart;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final target = run.todayTarget(now);
    final done = run.pagesOn(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // R2-٤: النسبة و«من ٦٠٤» كانوا مش موجودين في شجرة الوصول، فقارئ
        // الشاشة كان بيعدّي على دايرة التقدم كأنها صورة.
        Semantics(
          label: 'نسبة الإنجاز ${arabicDigits((run.fraction * 100).round())}٪، '
              '${arabicDigits(run.pagesRead)} من '
              '${arabicDigits(KhatmaRun.totalPages)} صفحة',
          child: ExcludeSemantics(
            child: SizedBox(
              width: 160,
              height: 160,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 160,
                    height: 160,
                    child: CircularProgressIndicator(
                      value: run.fraction,
                      strokeWidth: 10,
                      backgroundColor: colors.outline.withValues(alpha: 0.2),
                      valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${arabicDigits((run.fraction * 100).round())}٪',
                        style: TextStyle(
                          fontFamily: TarteelTokens.headingFontFamily,
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: colors.onSurface,
                        ),
                      ),
                      Text(
                        '${arabicDigits(run.pagesRead)} من ${arabicDigits(KhatmaRun.totalPages)}',
                        style: TextStyle(
                          fontFamily: TarteelTokens.bodyFontFamily,
                          fontSize: 12,
                          color: colors.outline,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: TarteelTokens.spaceLg),
        Container(
          padding: const EdgeInsets.all(TarteelTokens.spaceMd),
          decoration: BoxDecoration(
            color: Color.alphaBlend(
              colors.primary.withValues(alpha: 0.10),
              colors.surface,
            ),
            borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
          ),
          child: Semantics(
            label: 'ورد النهاردة ${_pagesLabel(target)}، '
                'قرأت النهاردة ${_pagesLabel(done)}، '
                'باقي ${arabicDigits(run.daysLeft(now))} يومًا',
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ورد النهاردة: ${_pagesLabel(target)}',
                    style: TextStyle(
                      fontFamily: TarteelTokens.headingFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'قرأت النهاردة ${_pagesLabel(done)} · باقي ${arabicDigits(run.daysLeft(now))} يومًا',
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 13,
                      color: colors.outline,
                    ),
                  ),
                  if (run.streak(now) > 1) ...[
                    const SizedBox(height: 4),
                    Text(
                      'سلسلة ${arabicDigits(run.streak(now))} أيام متتالية',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 13,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: TarteelTokens.spaceMd),
        FilledButton.icon(
          onPressed: onRead,
          icon: const Icon(Icons.menu_book_outlined),
          label: const Text('اقرأ ورد النهاردة'),
        ),
        const SizedBox(height: TarteelTokens.spaceSm),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onAddPage,
                child: const Text('+ صفحة'),
              ),
            ),
            const SizedBox(width: TarteelTokens.spaceXs),
            Expanded(
              child: OutlinedButton(
                onPressed: onRemovePage,
                child: const Text('− صفحة'),
              ),
            ),
          ],
        ),
        const SizedBox(height: TarteelTokens.spaceSm),
        Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: onFinish,
                child: const Text('أنهيت الختمة'),
              ),
            ),
            const SizedBox(width: TarteelTokens.spaceXs),
            Expanded(
              child: TextButton(
                onPressed: onRestart,
                child: const Text('ابدأ من جديد'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

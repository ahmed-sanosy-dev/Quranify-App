import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/khatma_plan.dart';
import 'package:quran_fi/services/listening_progress.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة الختمة (FR-30): الهدف بوحدة يختارها المستخدم — جزء أو صفحة أو آية —
/// مع حفظ التقدّم.
///
/// قرار أحمد ١٠ ديسمبر ٢٠٢٦: «خليه جزء و صفحة و آية». الأهداف: ٣٠ جزءًا،
/// ٦٠٤ صفحات، ٦٢٣٦ آية، وحدود كل وحدة من فهرس تنزيل نفسه.
class KhatmaPage extends StatefulWidget {
  const KhatmaPage({super.key, this.store, this.divisions});

  final KhatmaPlanStore? store;
  final KhatmaDivisions? divisions;

  @override
  State<KhatmaPage> createState() => _KhatmaPageState();
}

class _KhatmaPageState extends State<KhatmaPage> {
  late final KhatmaPlanStore _store = widget.store ?? KhatmaPlanStore();
  KhatmaDivisions? _divisions;
  ListeningProgressStore? _listening;
  KhatmaUnit _selected = KhatmaUnit.juz;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _divisions = widget.divisions ?? await KhatmaDivisions.load();
    _listening = getIt.isRegistered<ListeningProgressStore>()
        ? getIt<ListeningProgressStore>()
        : null;
    await _store.load();
    _selected = _store.plan?.unit ?? KhatmaUnit.juz;
    if (!mounted) return;
    setState(() => _ready = true);
  }

  /// آخر آية وصلها المستخدم في كل سورة، من مواضع الاستماع المسجّلة.
  Map<int, int> _coveredFromListening() {
    final store = _listening;
    if (store == null) return const <int, int>{};
    final covered = <int, int>{};
    for (final progress in store.all) {
      final last = progress.lastAyah;
      if (last != null && last > 0) covered[progress.surahId] = last;
    }
    return covered;
  }

  Future<void> _startPlan() async {
    await _store.start(_selected);
    if (!mounted) return;
    setState(() {});
  }

  /// «ابدأ من جديد»: يمسح الخطة ويرجّع اختيار الوحدة، فمافيش ختمة تتغيّر
  /// وحدتها من غير ما المستخدم يشوف الاختيار.
  Future<void> _restart() async {
    await _store.clear();
    if (!mounted) return;
    setState(() => _selected = KhatmaUnit.juz);
  }

  Future<void> _syncFromListening() async {
    final divisions = _divisions;
    final plan = _store.plan;
    if (divisions == null || plan == null) return;
    final units = divisions.completedUnits(plan.unit, _coveredFromListening());
    await _store.setCompletedUnits(units);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('حُسب من الاستماع: ${plan.unit.countLabel(units)}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final plan = _store.plan;

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('الختمة')),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TarteelTokens.spaceLg,
                    TarteelTokens.spaceMd,
                    TarteelTokens.spaceLg,
                    0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (plan == null)
                        Text(
                          'اختر وحدة الهدف',
                          style: TextStyle(
                            fontFamily: TarteelTokens.headingFontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                      const SizedBox(height: TarteelTokens.spaceSm),
                      if (plan == null) ...[
                        Row(
                          children: [
                            for (final unit in KhatmaUnit.values) ...[
                              _UnitChip(
                                label: unit.arabicName,
                                selected: _selected == unit,
                                onTap: () => setState(() => _selected = unit),
                              ),
                              const SizedBox(width: TarteelTokens.spaceXs),
                            ],
                          ],
                        ),
                        const SizedBox(height: TarteelTokens.spaceMd),
                        Text(
                          'ختمة كاملة = ${_selected.countLabel(_selected.targetCount)}',
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            color: colors.outline,
                          ),
                        ),
                      ] else
                        Text(
                          'الختمة الحالية بوحدة «${plan.unit.arabicName}» · '
                          '${plan.unit.countLabel(plan.targetCount)}',
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            color: colors.outline,
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: plan == null
                      ? Center(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(
                              TarteelTokens.spaceLg,
                              TarteelTokens.spaceMd,
                              TarteelTokens.spaceLg,
                              TarteelTokens.spaceXl,
                            ),
                            child: _EmptyPlan(
                              onStart: _startPlan,
                              unitLabel: _selected.arabicName,
                            ),
                          ),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(
                            TarteelTokens.spaceLg,
                            TarteelTokens.spaceLg,
                            TarteelTokens.spaceLg,
                            TarteelTokens.spaceXl,
                          ),
                          child: _PlanCard(
                            plan: plan,
                            onAdd: () async {
                              await _store.addCompletedUnit();
                              if (mounted) setState(() {});
                            },
                            onSync: _syncFromListening,
                            onRestart: _restart,
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}

/// زر الإجراء الأساسي: خلفية accent ونص داكن صريح، لأن لون onPrimary في هذا
/// الثيم يساوي accent نفسه فيصير النص غير مرئي.
ButtonStyle _primaryButtonStyle(ColorScheme colors) => FilledButton.styleFrom(
      backgroundColor: colors.primary,
      foregroundColor: colors.surface,
      padding: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceLg,
        vertical: 14,
      ),
      textStyle: TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );

class _UnitChip extends StatelessWidget {
  const _UnitChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: TarteelTokens.motion,
        curve: TarteelTokens.motionCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceMd,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected
              ? colors.primary
              : Color.alphaBlend(
                  colors.primary.withValues(alpha: 0.08),
                  colors.surface,
                ),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? colors.surface : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

class _EmptyPlan extends StatelessWidget {
  const _EmptyPlan({required this.onStart, required this.unitLabel});

  final Future<void> Function() onStart;
  final String unitLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(TarteelTokens.spaceLg),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: 0.10),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: 0.16),
            ),
            child: Icon(
              Icons.flag_outlined,
              size: 30,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceMd),
          Text(
            'مفيش ختمة شغّالة',
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            'ثلاث خطوات وتكون الختمة جاهزة:',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              height: 1.7,
              color: colors.outline,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          // خطوات الإنشاء ظاهرة من جوّه الختمة نفسها، مش مخفية في الإعدادات.
          _CreateStep(
            number: '١',
            title: 'الوحدة',
            detail: 'جزء أو صفحة أو آية أو ورد يومي',
            colors: colors,
          ),
          _CreateStep(
            number: '٢',
            title: 'الهدف',
            detail: 'العدد اللي عايز تخلصه',
            colors: colors,
          ),
          _CreateStep(
            number: '٣',
            title: 'البداية',
            detail: 'ابدأ من أول المصحف أو من موضع تختاره',
            colors: colors,
          ),
          const SizedBox(height: TarteelTokens.spaceMd),
          FilledButton(
            onPressed: () => onStart(),
            style: _primaryButtonStyle(colors),
            child: const Text('إنشاء ختمة'),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.onAdd,
    required this.onSync,
    required this.onRestart,
  });

  final KhatmaPlan plan;
  final Future<void> Function() onAdd;
  final Future<void> Function() onSync;
  final Future<void> Function() onRestart;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(TarteelTokens.spaceLg),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          colors.primary.withValues(alpha: 0.10),
          colors.surface,
        ),
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 160,
            height: 160,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 160,
                  height: 160,
                  child: CircularProgressIndicator(
                    value: plan.fraction,
                    strokeWidth: 10,
                    backgroundColor: colors.outline.withValues(alpha: 0.2),
                    valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${arabicDigits((plan.fraction * 100).round())}٪',
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      'من الختمة',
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
          const SizedBox(height: TarteelTokens.spaceMd),
          Text(
            plan.completedUnits == 0
                ? 'لم تُتمّ أيَّ ${plan.unit.arabicName} بعد'
                : 'أتممت ${plan.unit.countLabel(plan.completedUnits)} '
                    'من ${plan.unit.countLabel(plan.targetCount)}',
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            plan.isComplete
                ? 'تمّت الختمة، تقبّل الله'
                : 'الباقي ${plan.unit.countLabel(plan.remaining)}',
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              color: colors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceMd),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: TarteelTokens.spaceXs,
            runSpacing: TarteelTokens.spaceXs,
            children: [
              FilledButton(
                onPressed: plan.isComplete ? null : () => onAdd(),
                style: _primaryButtonStyle(colors),
                child: Text('أتممت ${plan.unit.arabicName}'),
              ),
              OutlinedButton(
                onPressed: () => onSync(),
                child: const Text('احسب من الاستماع'),
              ),
              TextButton(
                onPressed: () => onRestart(),
                child: const Text('ابدأ من جديد'),
              ),
            ],
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          Text(
            'التقدّم بيتحفظ على الجهاز. زر «أتممت» يسجّل وحدة بيدك، '
            'وزر «احسب من الاستماع» يقرأ آخر آية وصلتها في كل سورة.',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 11,
              height: 1.6,
              color: colors.outline,
            ),
          ),
        ],
      ),
    );
  }
}

/// صف خطوة واحدة في شرح إنشاء الختمة.
class _CreateStep extends StatelessWidget {
  const _CreateStep({
    required this.number,
    required this.title,
    required this.detail,
    required this.colors,
  });

  final String number;
  final String title;
  final String detail;
  final ColorScheme colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.primary.withValues(alpha: 0.16),
            ),
            child: Text(
              number,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(width: TarteelTokens.spaceSm),
          Text(
            title,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              detail,
              textAlign: TextAlign.start,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                color: colors.outline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

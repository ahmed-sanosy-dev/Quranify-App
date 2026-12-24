import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/components/bead_ring_painter.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// بيانات عدّاد التسبيح كما تظهر أول ما الشاشة تفتح.
class SbTasbihData {
  const SbTasbihData({
    required this.adhkar,
    this.dhikrIndex = 0,
    this.count = 0,
    this.target = 33,
    this.cycles = 0,
  });

  final List<TasbihDhikr> adhkar;
  final int dhikrIndex;
  final int count;
  final int target;

  /// عدد الدورات الكاملة — عدّاد موجود في الشاشة القديمة واتشال في التصميم.
  final int cycles;
}

/// التسبيح — تصميم `tasbih_*` (٦ فريمات).
///
/// الشكل من الفريم: حلقة ٢٠٠dp فيها العدّاد ٤٤/٧٠٠ بلون التمييز وتحته «من ٣٣»،
/// ثم نص الذكر، ثم شرائح اختيار الذكر، ثم زرّين (تصفير · حفظ الورد).
///
/// **رقم واحد في مكان واحد:** العدّاد جوه الحلقة بس، والهدف في سطر «من ٣٣»
/// بس — مفيش تكرار للاتنين في الرأس ولا في أي مكان تاني.
///
/// **اللمس:** الحلقة كلها (٢٠٠×٢٠٠) هي زر التسبيح، مش أيقونة صغيرة.
class TasbihScreenB extends StatefulWidget {
  const TasbihScreenB({
    super.key,
    this.load,
    this.onSave,
    this.onCountChanged,
    this.onReset,
    this.onBack,
  });

  /// مصدر الأذكار والعدّاد. الافتراضي: أذكار التطبيق المخزّنة.
  final Future<SbTasbihData> Function()? load;

  /// حفظ الورد. لو null الزرار بيظهر خامل بلون باهت.
  final Future<void> Function(int count, int dhikrIndex)? onSave;

  /// **كل تغيير في العدّاد** (تسبيحة، تصفير، تبديل ذكر). الشاشة مش مسؤولة
  /// عن التخزين، لكنها الوحيدة اللي عارفة الرقم الحالي والهدف — فبتبلّغ
  /// الباني عند كل تغيير. قبل كده الرقم كان محلي بس وبيضيع لو المستخدم خرج
  /// من غير ما يدوس «حفظ الورد» (اتشاف في اختبار الترقية على المحاكي).
  final Future<void> Function(int count, int target, int dhikrIndex)?
      onCountChanged;

  /// تصفير العداد (الحفظ مش شغل الشاشة).
  final VoidCallback? onReset;

  final VoidCallback? onBack;

  @override
  State<TasbihScreenB> createState() => _TasbihScreenBState();
}

class _TasbihScreenBState extends State<TasbihScreenB>
    with SbLoadMixin<TasbihScreenB, SbTasbihData> {
  int _count = 0;
  int _target = 33;
  int _dhikrIndex = 0;

  @override
  Future<SbTasbihData> loadData() =>
      widget.load?.call() ??
      Future<SbTasbihData>.value(
        const SbTasbihData(adhkar: kTasbihAdhkar),
      );

  @override
  bool isEmptyData(SbTasbihData value) => value.adhkar.isEmpty;

  @override
  void onDataLoaded(SbTasbihData value) {
    if (value.adhkar.isEmpty) return;
    _count = value.count;
    _target = value.target;
    _dhikrIndex = value.dhikrIndex.clamp(0, value.adhkar.length - 1);
  }

  void _tap() {
    HapticFeedback.lightImpact();
    setState(() => _count += 1);
    _persist();
  }

  void _reset() {
    setState(() => _count = 0);
    _persist();
    widget.onReset?.call();
  }

  /// الحفظ بيحصل مع كل تسبيحة، مش عند الخروج: النظام ممكن يقتل التطبيق في
  /// أي لحظة، والعدّاد اللي اتعدّ ما يرجعش صفر.
  void _persist() => widget.onCountChanged?.call(_count, _target, _dhikrIndex);

  void _selectDhikr(int index) {
    if (index == _dhikrIndex) return;
    setState(() {
      _dhikrIndex = index;
      _count = 0;
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    final SbTasbihData? data = sbValue;
    return SbScreen(
      title: SbStrings.tasbihTitle,
      subtitle: switch (sbPhase) {
        SbPhase.loading => SbStrings.tasbihLoadingSubtitle,
        SbPhase.empty => SbStrings.tasbihEmptySubtitle,
        SbPhase.error => SbStrings.tasbihErrorSubtitle,
        SbPhase.ready => null,
      },
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: switch (sbPhase) {
        SbPhase.loading => const _TasbihLoading(),
        SbPhase.error => SbErrorView(
            title: SbStrings.tasbihErrorTitle,
            hint: SbStrings.tasbihErrorHint,
            onRetry: () => setState(reload),
            secondary: SbGhostButton(
              label: SbStrings.tasbihContinueWithoutSave,
              onPressed: () => setState(reload),
            ),
          ),
        SbPhase.empty => SbEmptyView(
            icon: Icons.auto_awesome_outlined,
            title: SbStrings.tasbihEmptyTitle,
            hint: SbStrings.tasbihEmptyHint,
            action: SbPrimaryButton(
              label: SbStrings.tasbihEmptyAction,
              icon: Icons.play_arrow,
              onPressed: () => setState(reload),
            ),
          ),
        SbPhase.ready => _TasbihBody(
            data: data!,
            count: _count,
            target: _target,

            dhikrIndex: _dhikrIndex,
            onTap: _tap,
            onReset: _reset,
            onSelectDhikr: _selectDhikr,
            onSave: widget.onSave == null
                ? null
                : () => widget.onSave!(_count, _dhikrIndex),
          ),
      },
    );
  }
}

class _TasbihBody extends StatelessWidget {
  const _TasbihBody({
    required this.data,
    required this.count,
    required this.target,
    required this.dhikrIndex,
    required this.onTap,
    required this.onReset,
    required this.onSelectDhikr,
    required this.onSave,
  });

  final SbTasbihData data;
  final int count;
  final int target;
  final int dhikrIndex;
  final VoidCallback onTap;
  final VoidCallback onReset;
  final ValueChanged<int> onSelectDhikr;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final String dhikr = data.adhkar[dhikrIndex].text;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceMd,
        0,
        TarteelTokens.spaceMd,
        TarteelTokens.spaceXl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _CounterRing(
            count: count,
            target: target,
            cycles: data.cycles,
            onTap: onTap,
          ),
          // عدّاد الدورات رجع: كان في الشاشة القديمة تحت الذكر، وهنا تحت
          // الحلقة عشان ما يزاحمش الرقم جوه الدايرة.
          //
          // **وبيختفي وهو صفر:** «٠» عربي-هندي = نقطة، والسطر كان بيقرا
          // «الدورات: .» — مفيش دورة خلصت = مفيش حاجة تتقال.
          if (data.cycles > 0) ...<Widget>[
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              SbStrings.tasbihCycles(data.cycles),
              key: const ValueKey<String>('sb-tasbih-cycles'),
              textAlign: TextAlign.center,
              style: sbCaption(context),
            ),
          ],
          const SizedBox(height: TarteelTokens.spaceMd),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceXs),
            child: Text(
              dhikr,
              key: const ValueKey<String>('sb-tasbih-dhikr'),
              textAlign: TextAlign.center,
              style: sbBody(context, size: 13.5).copyWith(
                fontWeight: FontWeight.w700,
                height: 1.7,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: TarteelTokens.spaceXs,
            runSpacing: TarteelTokens.spaceXs,
            children: <Widget>[
              for (int i = 0; i < data.adhkar.length; i++)
                _DhikrChip(
                  key: ValueKey<String>('sb-tasbih-chip-$i'),
                  label: data.adhkar[i].text,
                  selected: i == dhikrIndex,
                  onTap: () => onSelectDhikr(i),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: SbGhostButton(
                  label: SbStrings.tasbihReset,
                  onPressed: onReset,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SbPrimaryButton(
                  label: SbStrings.tasbihSave,
                  onPressed: onSave,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// الحلقة: قرص ٢٠٠dp فيه العدّاد، وكلها هدف اللمس.
class _CounterRing extends StatelessWidget {
  const _CounterRing({
    required this.count,
    required this.target,
    required this.cycles,
    required this.onTap,
  });

  final int count;
  final int target;
  final int cycles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Center(
      child: Semantics(
        button: true,
        label: SbStrings.tasbihTap,
        value: '${SbStrings.number(count)} ${SbStrings.tasbihOf} '
            '${SbStrings.number(target)}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            key: const ValueKey<String>('sb-tasbih-ring'),
            width: 200,
            height: 200,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                // **الخرز هو التقدّم** — مفيش قوس فوقه، عشان ما يبقوش تقدّمين
                // لنفس الحاجة. الحبّة الحالية مكبّرة وملوّنة، واللي خلصت
                // مملوءة، والباقي مطفي — نفس رسّام الشاشة القديمة.
                if (BeadRingPainter.usesBeads(target > 0 ? target : 33))
                  SizedBox(
                  width: 200,
                  height: 200,
                  child: CustomPaint(
                    painter: BeadRingPainter(
                      total: target > 0 ? target : 33,
                      count: count,
                      pop: 1,
                      inset: 6,
                      accent: palette.accent,
                      dim: palette.secondaryText.withValues(alpha: 0.45),
                      onAccent: palette.surface,
                    ),
                  ),
                )
                else ...<Widget>[
                  // فوق ٩٩: قوس تقدّم ناعم — الحبّات مش ممكنة على المقاس ده.
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: CircularProgressIndicator(
                      value: 1,
                      strokeWidth: 14,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        palette.secondaryText.withValues(alpha: 0.18),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    height: 200,
                    child: CircularProgressIndicator(
                      value: target <= 0
                          ? 0
                          : (count / target).clamp(0.0, 1.0).toDouble(),
                      strokeWidth: 14,
                      strokeCap: StrokeCap.round,
                      valueColor: AlwaysStoppedAnimation<Color>(palette.accent),
                    ),
                  ),
                ],
                Container(
                  width: 172,
                  height: 172,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.lineColor),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        SbStrings.number(count),
                        style: TextStyle(
                          fontFamily: TarteelTokens.headingFontFamily,
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: palette.accent,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        SbStrings.ofTarget(target),
                        style: sbCaption(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شريحة ذكر: ٤٨dp على الأقل في الارتفاع، والمختار بيتلوّن.
class _DhikrChip extends StatelessWidget {
  const _DhikrChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected
            ? palette.accent.withValues(alpha: TarteelTokens.accentWashOpacity)
            : palette.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: kSbMinTapTarget,
              minWidth: kSbMinTapTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? palette.accent.withValues(
                        alpha: TarteelTokens.accentWashBorderOpacity,
                      )
                    : palette.lineColor,
              ),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sbBody(context, size: 11.5).copyWith(
                  fontWeight: FontWeight.w700,
                  color: selected ? palette.accent : palette.secondaryText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// تحميل الشاشة: حلقة باهتة بنفس المقاس + شرائح.
class _TasbihLoading extends StatelessWidget {
  const _TasbihLoading();

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Semantics(
      label: SbStrings.loading,
      liveRegion: true,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceMd,
          0,
          TarteelTokens.spaceMd,
          TarteelTokens.spaceXl,
        ),
        child: Column(
          children: <Widget>[
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.secondaryText.withValues(alpha: 0.18),
                  width: 14,
                ),
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceMd),
            Container(
              width: 180,
              height: 13,
              decoration: BoxDecoration(
                color: palette.secondaryText.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/components/bead_ring_painter.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// السبحة الرقمية (FR-29).
///
/// خرز حقيقي على دائرة بعدد الهدف: الخرزة الحالية مكبَّرة وملوّنة، والتي خلصت
/// مملوءة باللون، والباقي مطفي. اللمس يحرّك الخرزة بأنيميشن قصير مع هزّاز،
/// والنص المشكول من OpenDua v0.0.4 فوق الخرز بحجم كبير.
class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage>
    with SingleTickerProviderStateMixin {
  late final TasbihState state = getIt<TasbihState>();
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: TarteelTokens.motion,
  );

  @override
  void initState() {
    super.initState();
    state.load();
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  void _tap() {
    HapticFeedback.lightImpact();
    _pop.forward(from: 0);
    state.increment();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final dhikr =
        kTasbihAdhkar[state.dhikrIndex.clamp(0, kTasbihAdhkar.length - 1)];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.tasbih,
          style: TextStyle(
            fontFamily: TarteelTokens.headingFontFamily,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[state, _pop]),
        builder: (context, _) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final ringSize = math.min(
                  constraints.maxWidth - 24, constraints.maxHeight * 0.62);
              return Column(
                children: [
                  const SizedBox(height: TarteelTokens.spaceMd),
                  // النص: العنوان البصري الأول للشاشة.
                  AnimatedSwitcher(
                    duration: TarteelTokens.motion,
                    child: Text(
                      dhikr.text,
                      key: ValueKey<int>(state.dhikrIndex),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 34,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: TarteelTokens.spaceXs),
                  Text(
                    l10n.tasbihCycles(l10n.digits(state.cycles)),
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 13,
                      color: scheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Semantics(
                        button: true,
                        label: l10n.tasbihTapHint,
                        value: arabicDigits(state.count),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _tap,
                          child: SizedBox(
                            key: const ValueKey<String>('tasbih-ring'),
                            width: ringSize,
                            height: ringSize,
                            child: CustomPaint(
                              painter: BeadRingPainter(
                                total: state.target > 0 ? state.target : 33,
                                count: state.count,
                                pop: 1 - _pop.value,
                                accent: scheme.primary,
                                dim: scheme.secondary,
                                onAccent: scheme.onPrimary,
                                // نفس مقاسات الشاشة القديمة بالظبط.
                                beadDiameter:
                                    BeadRingPainter.legacyBeadDiameter(
                                        state.target > 0 ? state.target : 33),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      arabicDigits(state.count),
                                      style: TextStyle(
                                        fontFamily:
                                            TarteelTokens.headingFontFamily,
                                        fontSize: ringSize * 0.28,
                                        fontWeight: FontWeight.w700,
                                        color: scheme.onSurface,
                                      ),
                                    ),
                                    if (state.isComplete)
                                      Text(
                                        l10n.tasbihComplete,
                                        style: TextStyle(
                                          fontFamily:
                                              TarteelTokens.bodyFontFamily,
                                          fontSize: 14,
                                          color: scheme.primary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // اختيار الذكر: أربعة أزرار تحمل النص نفسه بلا صياغة.
                  Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: TarteelTokens.spaceMd),
                    child: Wrap(
                      spacing: TarteelTokens.spaceXs,
                      runSpacing: TarteelTokens.spaceXs,
                      alignment: WrapAlignment.center,
                      children: [
                        for (var i = 0; i < kTasbihAdhkar.length; i++)
                          _DhikrPill(
                            text: kTasbihAdhkar[i].text,
                            selected: i == state.dhikrIndex,
                            onTap: () => state.setDhikr(i),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TarteelTokens.spaceSm),
                  _TargetRow(
                    target: state.target,
                    onPick: state.setTarget,
                    noneLabel: l10n.tasbihTargetNone,
                    resetLabel: l10n.tasbihReset,
                    onReset: state.reset,
                  ),
                  const SizedBox(height: TarteelTokens.spaceMd),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// خرزة واحدة في شريط الذكر: نصها من المصدر، والاختيار بإطار لوني.
class _DhikrPill extends StatelessWidget {
  const _DhikrPill({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
        onTap: onTap,
        child: AnimatedContainer(
          duration: TarteelTokens.motion,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.16)
                : scheme.secondary,
            borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
            border: Border.all(
              color: selected ? scheme.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: 15,
              color: scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// الهدف والتصفير: جزء من التكوين لا شريط منفصل.
class _TargetRow extends StatelessWidget {
  const _TargetRow({
    required this.target,
    required this.onPick,
    required this.noneLabel,
    required this.resetLabel,
    required this.onReset,
  });

  final int target;
  final ValueChanged<int> onPick;
  final String noneLabel;
  final String resetLabel;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final value in TasbihState.targets) ...[
          Semantics(
            button: true,
            selected: value == target,
            child: InkWell(
              borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
              onTap: () => onPick(value),
              child: AnimatedContainer(
                duration: TarteelTokens.motion,
                constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: value == target ? scheme.primary : scheme.secondary,
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                ),
                child: Text(
                  value == 0 ? noneLabel : arabicDigits(value),
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontWeight: FontWeight.w600,
                    color: value == target ? scheme.surface : scheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: TarteelTokens.spaceXs),
        ],
        IconButton(
          tooltip: resetLabel,
          onPressed: onReset,
          icon: const Icon(Icons.restart_alt),
          color: scheme.onSurface,
        ),
      ],
    );
  }
}


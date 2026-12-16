// ignore_for_file: deprecated_member_use
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/service_locator.dart';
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
                    l10n.tasbihCycles(arabicDigits(state.cycles)),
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
                              painter: _BeadRingPainter(
                                total: state.target > 0 ? state.target : 33,
                                count: state.count,
                                pop: 1 - _pop.value,
                                accent: scheme.primary,
                                dim: scheme.secondary,
                                onAccent: scheme.onPrimary,
                                text: scheme.onSurface,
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

/// يرسم السبحة: خيط دائري وخرز له مادة (تدرّج شعاعي، لمعة، ظل داخلي،
/// ظل خارجي)، وخرزة إمام أكبر عند نقطة البداية، وإضاءة واحدة لكل الخرز من
/// أعلى اليسار. الاتجاه RTL: الخرز يتقدّم للشمال مع كل لمسة.
class _BeadRingPainter extends CustomPainter {
  _BeadRingPainter({
    required this.total,
    required this.count,
    required this.pop,
    required this.accent,
    required this.dim,
    required this.onAccent,
    required this.text,
  });

  final int total;
  final int count;
  final double pop;
  final Color accent;
  final Color dim;
  final Color onAccent;
  final Color text;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 20;
    final baseBead = total > 60 ? 4.4 : (total > 40 ? 5.6 : 8.0);
    final currentIndex = count >= total ? total - 1 : count;

    canvas.drawCircle(
      center.translate(0, 8),
      radius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = dim.withValues(alpha: 0.85),
    );

    for (var i = 0; i < total; i++) {
      final angle = -math.pi / 2 - (2 * math.pi * i / total);
      final pos =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
      final isDone = i < count;
      final isCurrent = i == currentIndex;
      final isImam = i == 0;
      final popT = pop.clamp(0.0, 1.0);
      final scale = isCurrent ? 1 + 0.45 * popT : 1.0;
      final r = baseBead * (isImam ? 1.35 : 1.0) * scale;
      final base = isDone || isCurrent ? accent : dim;
      final light =
          Color.lerp(base, Colors.white, isDone || isCurrent ? 0.55 : 0.35)!;
      final dark = Color.lerp(base, Colors.black, 0.45)!;

      canvas.drawCircle(
        pos.translate(0.9, 1.8),
        r,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.45),
      );

      final rect = Rect.fromCircle(center: pos, radius: r);
      canvas.drawCircle(
        pos,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.45, -0.5),
            radius: 1.15,
            colors: <Color>[light, base, dark],
            stops: const <double>[0.0, 0.55, 1.0],
          ).createShader(rect),
      );

      canvas.drawCircle(
        pos.translate(r * 0.14, r * 0.16),
        r * 0.82,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.4
          ..color = dark.withValues(alpha: 0.5)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.4),
      );

      final specR = r * (isCurrent ? 0.28 + 0.12 * popT : 0.22);
      canvas.drawCircle(
        pos.translate(-r * 0.34, -r * 0.4),
        specR,
        Paint()
          ..shader = RadialGradient(
            colors: <Color>[
              Colors.white.withValues(alpha: isCurrent ? 0.9 : 0.65),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: specR)),
      );

      if (isImam) {
        canvas.drawCircle(
          pos,
          r + 3,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = onAccent.withValues(alpha: 0.5),
        );
      }
    }

    final imamPos = center + Offset(0, -radius);
    final tassel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = dim;
    for (var k = -1; k <= 1; k++) {
      canvas.drawLine(
        imamPos.translate(k * 2.4, baseBead * 1.6),
        imamPos.translate(k * 5.0, baseBead * 1.6 + 14),
        tassel,
      );
    }
  }

  @override
  bool shouldRepaint(_BeadRingPainter old) =>
      old.count != count || old.pop != pop || old.total != total;
}

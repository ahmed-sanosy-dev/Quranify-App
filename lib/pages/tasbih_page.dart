import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// السبحة الرقمية (FR-29).
///
/// عدّاد كبير بمنطقة لمس واسعة، وهدف قابل للتبديل (٣٣ / ٩٩ / بلا حد)، ودورات
/// محفوظة. لا نص ديني على الشاشة: يُضاف بقرار من أحمد مع مصدره الموثّق.
class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  late final TasbihState state = getIt<TasbihState>();

  @override
  void initState() {
    super.initState();
    state.load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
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
        animation: state,
        builder: (context, _) {
          final fraction = state.fraction;
          return Padding(
            padding: const EdgeInsets.all(TarteelTokens.spaceLg),
            child: Column(
              children: [
                Text(
                  l10n.tasbihCycles(state.cycles),
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: TarteelTokens.spaceLg),
                Expanded(
                  child: Center(
                    child: Semantics(
                      button: true,
                      label: l10n.tasbihTapHint,
                      value: '${state.count}',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: state.increment,
                        child: SizedBox(
                          width: 240,
                          height: 240,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              if (fraction != null)
                                SizedBox(
                                  width: 240,
                                  height: 240,
                                  child: CircularProgressIndicator(
                                    value: fraction,
                                    strokeWidth: 10,
                                    backgroundColor: scheme.secondary,
                                    color: scheme.primary,
                                  ),
                                )
                              else
                                Container(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: scheme.secondary, width: 10),
                                  ),
                                ),
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '${state.count}',
                                    style: TextStyle(
                                      fontFamily:
                                          TarteelTokens.headingFontFamily,
                                      fontSize: 72,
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
                                        color: scheme.primary,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: TarteelTokens.spaceLg),
                Wrap(
                  spacing: TarteelTokens.spaceSm,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final target in TasbihState.targets)
                      ChoiceChip(
                        label: Text(
                            target == 0 ? l10n.tasbihTargetNone : '$target'),
                        selected: state.target == target,
                        onSelected: (_) => state.setTarget(target),
                      ),
                  ],
                ),
                const SizedBox(height: TarteelTokens.spaceSm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: state.reset,
                      icon: const Icon(Icons.restart_alt),
                      label: Text(l10n.tasbihReset),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: scheme.onSurface,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: state.resetAll,
                      icon: const Icon(Icons.refresh),
                      label: Text(l10n.tasbihResetAll),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: scheme.error,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

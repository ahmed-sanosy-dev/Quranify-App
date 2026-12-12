import 'package:flutter/material.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// اختيار سرعة التلاوة.
///
/// الاختيار بيفعّل الإعداد معاه (`choose`): اللي بيختار ١٫٢٥× عايز يسمع بيها.
/// والإيقاف من الإعدادات بيرجّع ١× مع الاحتفاظ بالقيمة.
class PlaybackSpeedSheet extends StatelessWidget {
  const PlaybackSpeedSheet({super.key, this.settings});

  final PlaybackSpeedSettings? settings;

  PlaybackSpeedSettings get _settings =>
      settings ?? getIt<PlaybackSpeedSettings>();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(TarteelTokens.spaceLg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'سرعة التلاوة',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 20,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceMd),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: TarteelTokens.spaceSm,
              runSpacing: TarteelTokens.spaceSm,
              children: [
                for (final speed in PlaybackSpeed.values)
                  _SpeedChip(
                    speed: speed,
                    selected: speed == _settings.speed,
                    onTap: () async {
                      await _settings.choose(speed);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
            const SizedBox(height: TarteelTokens.spaceMd),
            Text(
              _settings.enabled
                  ? 'السرعة على التلاوة بس، مش على الأذان ولا أصوات الطبيعة، وبتفضل محفوظة لما تقفل التطبيق وتفتحه.'
                  : 'اختيار أي سرعة بيفعّلها على التلاوة، وبتفضل محفوظة بعد كده.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                color: colors.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpeedChip extends StatelessWidget {
  const _SpeedChip({
    required this.speed,
    required this.selected,
    required this.onTap,
  });

  final PlaybackSpeed speed;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(
        speed.labelAr,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 15,
          color: selected ? colors.onPrimary : colors.onSurface,
        ),
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      backgroundColor: colors.surfaceContainerHighest,
      selectedColor: colors.primary,
      side: BorderSide(color: colors.outlineVariant),
      padding: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceSm,
        vertical: TarteelTokens.spaceXs,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطر «الاتصال واقف» + زرار «جرّب تاني».
///
/// عيب ١٧ ديسمبر ٢٠٢٦: البَفَر وقف والواجهة فضلت بتقول «شغال». السطر ده
/// **بيوصف الحالة بس** — مش بيوقف الصوت ولا بيغيّر حالته. لو الصوت رجع
/// بيتحرك، صاحبه بيخفيه لوحده (`ValueListenableBuilder` على
/// `stalledNotifier`)، فالزرار ده باب اختياري مش إصلاح إجباري.
class ConnectionStalledNotice extends StatelessWidget {
  const ConnectionStalledNotice({
    super.key,
    required this.visible,
    this.onRetry,
  });

  final bool visible;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: TarteelTokens.spaceXs),
      padding: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceSm,
        vertical: TarteelTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: colors.secondary,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.wifi_off_outlined, size: 16, color: colors.primary),
          const SizedBox(width: TarteelTokens.spaceXs),
          Expanded(
            child: Text(
              'الاتصال واقف — الصوت مش بيتقدّم.',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                height: 1.4,
                color: colors.onSurface,
              ),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: colors.primary,
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceXs,
              ),
            ),
            child: Text(
              'جرّب تاني',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                // اللون صريح مش موروث: القياس أثبت إن الوراثة من
                // `foregroundColor` مش بتوصل لنص الزرار هنا.
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

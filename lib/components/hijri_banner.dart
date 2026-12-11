import 'package:flutter/material.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطر التاريخ الهجري في الرئيسية وشاشة المواقيت (طلب أحمد، ١٠ ديسمبر ٢٠٢٦).
///
/// تقويم على الجهاز بلا إنترنت (`HijriDate`): الشهور اللي أعلنتها دار الإفتاء
/// بتتعرض «· إعلان دار الإفتاء»، واللي لسه ما اتعلنتش بتتعرض «· تقديري —
/// بانتظار إعلان دار الإفتاء» بدل ما تتقدم على إنها مؤكدة.
class HijriBanner extends StatelessWidget {
  const HijriBanner({super.key, this.date, this.onTap});

  /// للاختبار: تاريخ ميلادي ثابت بدل «النهاردة».
  final DateTime? date;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hijri = HijriDate.fromGregorian(date ?? DateTime.now());
    return Semantics(
      button: onTap != null,
      label: 'التاريخ الهجري: ${hijri.label} ${hijri.sourceLabel}',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
          // ارتفاع ٤٨ على الأقل: هدف لمس مقبول (FR-24)، والنص بيتقص بدل ما
          // يفيض على الشاشات الضيقة.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceXs,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_month_outlined,
                      size: 16, color: colors.outline),
                  const SizedBox(width: TarteelTokens.spaceXs),
                  Flexible(
                    child: Text(
                      hijri.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 13,
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: TarteelTokens.spaceXs),
                  Flexible(
                    child: Text(
                      hijri.sourceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 11,
                        color: colors.outline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

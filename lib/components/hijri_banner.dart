import 'package:flutter/material.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطر التاريخ الهجري في الرئيسية وشاشة المواقيت (طلب أحمد، ١٠ ديسمبر ٢٠٢٦).
///
/// الحساب جدولي على الجهاز بلا إنترنت (`HijriDate`)، والسطر بيقول «حساب جدولي»
/// صراحةً لأن الرؤية المحلية ممكن تفرق يومًا.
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
      label: 'التاريخ الهجري: ${hijri.label}',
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
                      '· حساب جدولي',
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

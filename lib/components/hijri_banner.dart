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

  /// ساعة ثابتة للاختبارات.
  ///
  /// عيب (١٩ ديسمبر ٢٠٢٦): جولدنز الرئيسية في `test/shots` كانت بتفشل كل ما
  /// التاريخ الهجري يتغيّر — الجولدن المتسجّل «٨ رجب ١٤٤٨» والنهاردة «١٠ رجب».
  /// الجولدن ما ينفعش يعتمد على ساعة الجهاز.
  @visibleForTesting
  static DateTime? debugToday;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hijri = HijriDate.fromGregorian(
      date ?? debugToday ?? DateTime.now(),
    );
    return Semantics(
      button: onTap != null,
      label: hijri.confirmed
          ? 'التاريخ الهجري: ${hijri.label}، حسب إعلان دار الإفتاء المصرية'
          : 'التاريخ الهجري: ${hijri.label}، تقديري بانتظار إعلان دار الإفتاء',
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
                  // جملة واحدة مفهومة بدل «٦ رجب ١٤٤٨ هـ» + «· إعلان دار
                  // الإفتاء» مقطوعة لوحدها (١٥ ديسمبر ٢٠٢٦).
                  Flexible(
                    child: Text(
                      hijri.confirmed
                          ? '${hijri.label} — حسب إعلان دار الإفتاء المصرية'
                          : '${hijri.label} — تقديري، بانتظار إعلان دار الإفتاء',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        height: 1.35,
                        color: colors.onSurface.withValues(alpha: 0.85),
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

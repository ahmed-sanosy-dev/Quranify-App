import 'package:flutter/material.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// علامة الحاشية: قرص مليان بلون التمييز، الرقم جواه صغير وفاتح، مرفوع ٤dp.
///
/// **قاعدة الشكل في التطبيق كله:** دايرة بإطار = رقم الآية، قرص مليان = علامة
/// حاشية. ممنوع العكس.
///
/// السبب إنها قرص مش رقم عريان: المصمم جرّب الرقم لوحده ٨ و١١ و١٢px على ٣×
/// وتلاتتهم كانوا بيتقروا كشرطة غريبة وسط النص الإنجليزي.
class TranslationMarker extends StatelessWidget {
  const TranslationMarker({super.key, required this.number});

  final int number;

  static const double discSize = 12;

  /// الفراغ بين القرص وأول كلمة في الحاشية — نص قطر القرص.
  ///
  /// الفراغ بيتحط كـ`SizedBox` بين القرص والنص في الصف، مش حشوة على جانب
  /// واحد: الحشوة الجانبية بتقع على الناحية الغلط حسب اتجاه الصف، فسابت
  /// القرص ملزوق في «❶And owner…».
  static const double gap = 6;
  /// numeral-exempt: رقم الحاشية جوّه قرص ١٢dp — استثناء السبيك الصريح
  /// (الأرقام الصغيرة في قرص الحاشية مسموحة، ورقم الآية مش حاشية فمش مشمول).
  static const double digitSize = 8;
  static const double raise = 4;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: discSize,
      height: discSize,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.primary,
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Text(
            arabicDigits(number),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: digitSize,
              height: 1,
              fontWeight: FontWeight.w600,
              color: colors.onPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// نص الترجمة كسبان: النص زي ما أصدره الناشر، وكل `[12]` فيه بيبقى قرص
/// علامة. أي قوس تاني (`[i.e., stars]`) بيفضل نص عادي — القاعدة: أرقام بس.
///
/// **ترقيم العلامة محلي للآية:** القرص بيعرض ترتيب العلامة جوه الآية
/// (١، ٢، ٣…) مش رقمها العام في المصحف. السبب مقاس: الأرقام العامة
/// (1658، 1659…) أربع خانات في قرص ١٢dp بتطلع كتلة مش رقم، وكل الأقراص
/// بتبقى شكلها واحد — والعلامة اللي مش بتتقري ولا بتتميّز عن اللي جنبها
/// بتبقى نقطة، مش علامة.
///
/// **الالتصاق بالكلمة:** اتقاس على عروض من ٨٠ لـ٢٠٠dp إن القرص مابيتقذفش
/// لوحده في أول سطر — Flutter بيحفظ الـinline placeholder مع الكلمة اللي
/// قبله، فمش محتاجين أي لاصق زيادة (جرّبت `U+2060` وشيلته: النتيجة نفسها).
/// الاختبار بيثبت القاعدة دي على كل عرض، فأي تغيير في السلوك هيبان.
InlineSpan translationSpan({
  required String text,
  required TextStyle style,
}) {
  final spans = <InlineSpan>[];
  final pattern = RegExp(r'\[(\d+)\]');
  // الترقيم المحلي: أول علامة في الآية ١، اللي بعدها ٢… بنفس ترتيب النص،
  // فنفس الرقم بيتستخدم في قائمة الحواشي تحت الآية.
  var local = 0;
  var last = 0;
  for (final match in pattern.allMatches(text)) {
    local++;
    if (match.start > last) {
      spans
          .add(TextSpan(text: text.substring(last, match.start), style: style));
    }
    spans.add(
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Transform.translate(
            offset: const Offset(0, -TranslationMarker.raise),
            child: TranslationMarker(number: local),
          ),
        ),
      ),
    );
    last = match.end;
  }
  if (last < text.length) {
    spans.add(TextSpan(text: text.substring(last), style: style));
  }
  return TextSpan(style: style, children: spans);
}

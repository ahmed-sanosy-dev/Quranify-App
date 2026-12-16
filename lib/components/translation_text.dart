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
  var last = 0;
  for (final match in pattern.allMatches(text)) {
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
            child: TranslationMarker(number: int.parse(match.group(1)!)),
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

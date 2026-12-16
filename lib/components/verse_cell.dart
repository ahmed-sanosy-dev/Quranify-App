import 'package:flutter/material.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

import 'translation_text.dart';

/// خلية آية واحدة في سطح القراءة.
///
/// الشكل مقصود: العمود بيطول على قد المحتوى (مفيش ارتفاع ثابت)، فالترجمة لما
/// تتحط تحت العربية بتكبر الخلية عادي. الترجمة ليها `Directionality` بتاعها
/// (LTR) جوه صفحة RTL، وإلا النقط والأقواس والأرقام في الترجمة بتتقلب.
/// رقم الآية جوه صف العربية نفسه، فمستحيل يتصادم مع بلوك الترجمة اللي تحته.
class VerseCell extends StatelessWidget {
  const VerseCell({
    super.key,
    required this.verse,
    this.fontSize = 22,
    this.highlighted = false,
    this.highlightStyle = VerseHighlightStyle.color,
    this.translation,
    this.onTap,
  });

  final QuranVerse verse;
  final double fontSize;
  final bool highlighted;
  final VerseHighlightStyle highlightStyle;

  /// ترجمة الآية اللي بتتعرض تحتها (null = مفيش).
  final String? translation;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final markedText =
        highlighted && highlightStyle != VerseHighlightStyle.margin;
    // «هامش» و«الاثنان»: شريط ٣dp في الهامش الأيمن بطول أسطر الآية.
    final markedMargin = highlighted &&
        (highlightStyle == VerseHighlightStyle.margin ||
            highlightStyle == VerseHighlightStyle.both);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Text(
            verse.uthmani,
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: fontSize,
              height: 1.95,
              // علامة المتابعة (§١٩٫٢): الآية اللي بتتقرا بنص بلون التمييز،
              // من غير خلفية ولا إطار — الصفحة تفضل صفحة مصحف.
              color: markedText ? colors.primary : colors.onSurface,
            ),
          ),
        ),
        const SizedBox(width: TarteelTokens.spaceSm),
        // رقم الآية في نهاية الآية نفسها كما في المصحف، فلا يبقى سطر فارغ.
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.primary.withValues(alpha: 0.55)),
          ),
          child: Text(
            arabicDigits(verse.ayah),
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colors.primary,
            ),
          ),
        ),
      ],
    );
    final translationText = translation;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: Container(
        margin: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
        padding: EdgeInsets.only(
          top: highlighted ? TarteelTokens.spaceSm : 0,
          bottom: highlighted ? TarteelTokens.spaceSm : 0,
          left: markedMargin ? 0 : (highlighted ? TarteelTokens.spaceSm : 0),
          right: markedMargin ? 0 : (highlighted ? TarteelTokens.spaceSm : 0),
        ),
        decoration: markedMargin
            ? BoxDecoration(
                // نفس شريط رسّام الصفحات: ٣dp بلون التمييز بشفافية ٠٫٨٥،
                // على اليمين لأن الصفحة RTL والقراءة بتبدأ من اليمين.
                border: Border(
                  right: BorderSide(
                    color: colors.primary.withValues(alpha: 0.85),
                    width: 3,
                  ),
                ),
              )
            : null,
        child: translationText == null
            ? row
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  row,
                  Padding(
                    padding: const EdgeInsets.only(
                        top: TarteelTokens.spaceXs,
                        left: TarteelTokens.spaceSm,
                        right: TarteelTokens.spaceSm),
                    // النص اللاتيني بيتعرض باتجاه LTR جوه صفحة RTL، وإلا
                    // النقطة بتقفز لأول السطر (`.Say, He is Allah`).
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      // علامات الحواشي `[n]` بتبقى قرص جوه النص نفسه
                      // (translationSpan)، مش رقم عريان ومش طبقة فوق النص.
                      child: Text.rich(
                        translationSpan(
                          text: translationText,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            // ١٤sp بارتفاع سطر ١٫٦ (قرار المراجعة ١٦ ديسمبر).
                            fontSize: TarteelTokens.translationFontSize,
                            height: TarteelTokens.translationLineHeight,
                            color: colors.onSurface.withValues(alpha: 0.9),
                          ),
                        ),
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

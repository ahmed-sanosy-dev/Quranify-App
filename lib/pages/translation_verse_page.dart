import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:quran_fi/components/translation_text.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطح ترجمة آية واحدة (قرار المراجعة ١٦ ديسمبر ٢٠٢٦ — البند ج).
///
/// الترتيب من فوق لتحت: العربية، بعدها الترجمة، بعدها حواشي الآية، بعدها
/// الإسناد. سطح واحد بيتسحب بطوله — مش بلوك جوّه بطاقة، عشان الآية الطويلة
/// زي ٢:٢٨٢ وأسوأ حالة ٥٩:٢٣ (٨ حواشي و٧٧٧ حرف) يبقوا مقروئين كاملين.
///
/// الحواشي بتتطوى تمامًا لو الآية مالهاش حواشي — ٤٦٢٣ آية كده، يعني الحالة
/// الشائعة مش استثناء. مفيش خط فاصل ولا مساحة محجوزة في الحالة دي.
class TranslationVersePage extends StatelessWidget {
  const TranslationVersePage({
    super.key,
    required this.verse,
    required this.translated,
    required this.meta,
    this.surahName,
  });

  final QuranVerse verse;
  final TranslatedVerse translated;
  final TranslationMeta meta;
  final String? surahName;

  /// فتح السطح لآية: بيقرا الترجمة المختارة من الأصول وبعدها بيدفع الصفحة.
  static Future<void> open(
    BuildContext context, {
    required QuranVerse verse,
    String? surahName,
  }) async {
    // ٢١ ديسمبر ٢٠٢٦: الاختيار بقى ممكن يكون عربي (المختصر في التفسير) —
    // بيتنزّل عند الطلب ومش محزوم في التطبيق.
    final key = await selectedTranslationKey();
    final translated =
        await TranslationSource().verse(key, verse.surah, verse.ayah);
    final meta = await translationChoiceMeta(key);
    if (!context.mounted || translated == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TranslationVersePage(
          verse: verse,
          translated: translated,
          meta: meta,
          surahName: surahName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final notes = translated.notes;
    // الحواشي بترتيب ظهور علاماتها في النص، فترقيمها المحلي (١، ٢، ٣…) هو
    // نفسه اللي جوه الأقراص في الترجمة فوق.
    final ordered = [
      for (final number in translated.markerNumbers)
        if (notes.containsKey(number)) number,
    ];

    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          '${surahName ?? 'سورة ${arabicDigits(verse.surah)}'} · '
          'الآية ${arabicDigits(verse.ayah)}',
        ),
      ),
      // ٢١ ديسمبر ٢٠٢٦ (مراجعة الأب): الآية القصيرة والترجمتها كانوا واخدين
      // التلت العلوي والباقي فراغ. السطح بقى بيتوسّط رأسيًا لما المحتوى أقصر
      // من الشاشة، ويفضل يتسحب من فوق زي ما هو لما يطول (٢:٢٨٢ و٥٩:٢٣).
      body: LayoutBuilder(
        builder: (context, constraints) {
          final padding = EdgeInsets.only(
            top: TarteelTokens.spaceLg,
            left: TarteelTokens.spaceLg,
            right: TarteelTokens.spaceLg,
            bottom: TarteelNavGeometry.contentBottomPadding(context),
          );
          return SingleChildScrollView(
            padding: padding,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(
                  0,
                  constraints.maxHeight -
                      padding.top -
                      padding.bottom,
                ),
              ),
              child: Column(
                // ٢٤ ديسمبر ٢٠٢٦ — **ده بيلغي قرار ٢١ ديسمبر**:
                //
                // ٢١ ديسمبر ٢٠٢٦ كان التوسيط الرأسي مقصود عشان الآية القصيرة
                // ما تسيبش فراغ تحت. القرار المعتمد دلوقتي (٢٤ ديسمبر ٢٠٢٦)
                // إن الاتساق مع صفحة القراءة أهم: المحتوى يبدأ من تحت الهيدر
                // في كل أسطح القراءة، ومفيش فراغ مالوش سبب. التوسيط القديم
                // ملغي — لو رجع يوم، يرجع بقرار جديد مش باستعادة الكود ده.
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
          // العربية أولًا: الآية اللي بيتقرا معناها — كاملة، ورقمها في قرص
          // بإطار في آخرها (قاعدة الشكل: دايرة بإطار = رقم آية، قرص مليان =
          // علامة حاشية).
          Text.rich(
            TextSpan(
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 24,
                height: 1.95,
                color: colors.onSurface,
              ),
              children: [
                TextSpan(text: verse.uthmani),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Padding(
                    padding:
                        const EdgeInsets.only(right: TarteelTokens.spaceXs),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: colors.primary.withValues(alpha: 0.55)),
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
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.justify,
            textDirection: TextDirection.rtl,
          ),
          const SizedBox(height: TarteelTokens.spaceLg),
          // الترجمة باتجاهها هي، جوه صفحة RTL.
          Directionality(
            textDirection: meta.isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: Text.rich(
              translationSpan(
                text: translated.text,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: TarteelTokens.translationFontSize,
                  height: TarteelTokens.translationLineHeight,
                  color: colors.onSurface.withValues(alpha: 0.9),
                ),
              ),
            ),
          ),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              'الحواشي',
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            for (var i = 0; i < ordered.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: TarteelTokens.spaceXs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // نفس القرص اللي في النص، فالمستخدم بيربط الرقم بالحاشية.
                    // الفراغ بينه وبين النص `SizedBox` جوه الصف، مش حشوة
                    // جانبية — الحشوة بتقع على الناحية الغلط حسب اتجاه الصف.
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: TranslationMarker(number: i + 1),
                    ),
                    const SizedBox(width: TranslationMarker.gap),
                    Expanded(
                      child: Directionality(
                        textDirection:
                            meta.isRtl ? TextDirection.rtl : TextDirection.ltr,
                        child: Text(
                          notes[ordered[i]]!,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            height: 1.6,
                            color: colors.onSurface.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: TarteelTokens.spaceLg),
          // الإسناد: العنوان والنسخة من meta.json — العنوان فيه الناشر جواه
          // فمش بنكرره. ورقم النسخة لاتيني (قرار ١٦ ديسمبر ٢٠٢٦): النسخة
          // معرّف مش عدد، ورقم بيتغيّر شكله بين الشاشات بيبقى نسختين.
          // ٢١ ديسمبر ٢٠٢٦: العربي (المختصر في التفسير) محتاج نسبة كاملة —
          // المركز والمصدر — مش عنوان ورقم نسخة بس.
          Text(
            meta.language == 'ar'
                ? '${meta.title} — ${meta.publisher} · QUL · ${meta.version}'
                : '${meta.title} · ${meta.version}',
            textDirection: meta.isRtl ? TextDirection.rtl : TextDirection.ltr,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              height: 1.6,
              color: colors.onSurface.withValues(alpha: 0.6),
            ),
          ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

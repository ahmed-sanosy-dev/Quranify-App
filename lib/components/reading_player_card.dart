import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/tarteel_shadow.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطر حالة المشغّل: «الآية ٥ من ٣٠» وزيها «· موقوفة» لما يكون واقف.
///
/// الأرقام عربية-هندية زي باقي التطبيق، والعدد من بيانات السورة مش من نص.
String readingPlayerStatus({
  required int ayah,
  required int total,
  required bool playing,
}) {
  final base = 'الآية ${arabicDigits(ayah)} من ${arabicDigits(total)}';
  return playing ? base : '$base · موقوفة';
}

/// مشغّل التلاوة داخل صفحة القراءة (مواصفات التصميم §١٩٫٤).
///
/// بطاقة عائمة على ارتفاع ٦٢dp، حاشية ١٦ من الجانبين، وقاعدة على ١٠٨ من
/// تحت عشان تفضل فوق شريط التنقّل (اللي بقى ٣٦dp فوق منطقة الإيماءات). الشريط ٢dp بيمتلئ من اليمين لأن الصفحة RTL.
/// المشغّل مابيغادرش الصفحة ولا بيفتح شاشة تانية.
class ReadingPlayerCard extends StatelessWidget {
  const ReadingPlayerCard({
    super.key,
    required this.reciterName,
    required this.statusLine,
    required this.playing,
    required this.progress,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    this.repeatTimes = 0,
    this.onRepeat,
    this.repeatTimesListenable,
    this.progressListenable,
    this.availableWidth,
  });

  /// ٧٠dp مش ٦٢ (٢٢ ديسمبر ٢٠٢٦): الكارت ٦٢ كان بيحشر زرار ٤٢dp في صف ٤٨،
  /// فبين حرف الزرار السفلي وشريط التقدّم ١dp بس — بيتقري كأن الزرار راكب
  /// على الشريط — وظل الزرار (تمويه ١٦ وإزاحة ٤) بيرسم ~٢٠dp تحت الزرار
  /// فيخرج من حد الكارت ويتقصّ عند حدّه. القياس من صورة ٣×:
  /// قطر الزرار ٤٢dp · حرف الزرار السفلي على ٥١dp من حرف الكارت العلوي ·
  /// شريط التقدّم على ٥٢dp · حرف الكارت السفلي ٦٢dp → ١dp فراغ و١٠dp ظل
  /// خارج الحد. بعد التغيير: كارت ٧٠ · زرار ٤٠ · تمويه ١٠ وإزاحة ٢ →
  /// ٦dp بين الزرار والشريط و١٤dp تحت الزرار، والظل بيسيب ٢dp جوه الحد.
  static const double height = 70;
  static const double radius = 20;
  static const double sideInset = 16;

  /// موضع المشغّل من تحت: **بيُشتق من هندسة الشريط**، مش رقم مكتوب.
  ///
  /// §١٩٫٧: كل شريط عائم يجلس على `max(12dp, insets.bottom) + 12dp`. المشغّل
  /// قاعد فوق شريط التنقّل: نفس القاعدة + ارتفاع الشريط + الفاصل.
  /// على جهاز بهامش إيماءات ٢٤dp الناتج **١٠٨** (٣٦ + ٦٢ + ١٠) — نفس الرقم
  /// القديم؛ وعلى جهاز بهامش ١٢dp الناتج **٩٦**، والرقم المكتوب كان بيخلّي
  /// المشغّل بعيد عن الشريط بـ١٢dp زيادة.
  static const double gapAboveNav = 10;

  static double bottomOffsetFor(BuildContext context) =>
      TarteelNavGeometry.barBottom(context) +
      TarteelBottomNav.barHeight +
      gapAboveNav;
  static const double playButtonSize = 40;

  /// حجم اسم القارئ. ثابت على كل العروض: الضيق بيتعالج بسطر تانٍ
  /// (السطور بتتحدد بالقياس في `build`) مش بتصغير الخط.
  static const double kNameFontSize = 11.5;

  /// المسافة بين آخر المحتوى والمشغّل.
  static const double contentGap = 12;

  /// المسافة السفلية اللي محتاجها أي محتوى بيتحرّك تحت المشغّل.
  ///
  /// المشغّل قاعد على [bottomOffsetFor] من تحت وارتفاعه [height]، فحرفه
  /// العلوي على `bottomOffsetFor + height` — والمحتوى لازم يقف قبله
  /// بـ[contentGap].
  /// لما المشغّل مش ظاهر، المسافة بتيجي من هندسة الشريط + فراغ.
  static double contentBottomPadding(
    BuildContext context, {
    required bool playerVisible,
  }) {
    if (playerVisible) {
      return bottomOffsetFor(context) + height + contentGap;
    }
    return TarteelNavGeometry.contentBottomPadding(context) + contentGap + 4;
  }

  final String reciterName;

  /// سطر الحالة: «الآية ٥ من ٣٠» · «· موقوفة» · «· متصلة».
  final String statusLine;
  final bool playing;

  /// نسبة التقدّم ٠..١.
  final double progress;
  final VoidCallback onPlayPause;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  /// تكرار الآية الجارية: 0 = من غير تكرار، -1 = بلا نهاية.
  ///
  /// **الحالة بتتقرا من المشغّل الواحد، مش من الصفحة** — فلو المستخدم ضبط
  /// «تكرار ٣» وقفل الشاشة ورجع، الزرار لسه بيقول ٣.
  final int repeatTimes;

  /// نفس [repeatTimes] كإشارة: لو اتبعتت، الزرار بيعيد رسم نفسه لوحده.
  ///
  /// ٢٢ ديسمبر ٢٠٢٦: الصفحة كانت بتعمل `setState` على كل الصفحة كل ما
  /// التكرار يتغيّر وكل نبضة تقدّم، والكارت هو الوحيد اللي بيقرا القيمتين
  /// دول. إعادة بناء الصفحة كلها (Scaffold + PageView + آيات) عشان رقم في
  /// زرار كانت بتخلّي دوسة التكرار تستنى ٥ ثواني على المحاكي (ANR).
  final ValueListenable<int>? repeatTimesListenable;

  /// نفس [progress] كإشارة — الشريط هو الوحيد اللي بيقراه.
  final ValueListenable<double>? progressListenable;

  /// فتح اختيار التكرار. null = الزرار مش موجود.
  final VoidCallback? onRepeat;

  /// العرض المتاح للكارت. لو مش محدد، بيتحسب من عرض الشاشة ناقص الحاشية
  /// (الاستخدام المعتاد: الكارت بعرض الشاشة). الصفحة اللي بتحط الكارت في
  /// مكان أضيق لازم تعدّيه — القرار كله قايم على القياس ده.
  final double? availableWidth;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final scaler = MediaQuery.textScalerOf(context);
    final width =
        availableWidth ?? (MediaQuery.sizeOf(context).width - sideInset * 2);
    final narrow = width <= 300;
    final hPad = narrow ? 12.0 : TarteelTokens.spaceMd;
    final gap = narrow ? 4.0 : TarteelTokens.spaceXs;

    final nameStyle = TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: kNameFontSize,
      fontWeight: FontWeight.w700,
      color: colors.onSurface,
    );
    final statusStyle = TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: colors.onSurfaceVariant,
    );

    final buttonsWidth = 32 +
        gap +
        playButtonSize +
        gap +
        32 +
        (onRepeat != null ? gap + 48 : 0);
    final horizontalTextWidth =
        width - 2 - hPad * 2 - buttonsWidth - TarteelTokens.spaceMd;
    final stackedTextWidth = width - 2 - hPad * 2;

    /// قياس نص عند عرض معيّن بخطّه الحقيقي وبمقياس النظام: العرض الطبيعي
    /// (سطر واحد) وارتفاعه عند التفاف على `maxWidth`.
    ({double natural, double height}) measure(
        String text, TextStyle style, double maxWidth) {
      if (!maxWidth.isFinite || maxWidth <= 0) {
        return (natural: double.infinity, height: 0);
      }
      final oneLine = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: 1,
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout();
      final natural = oneLine.width;
      oneLine.dispose();
      final wrapped = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: maxWidth);
      final height = wrapped.height;
      wrapped.dispose();
      return (natural: natural, height: height);
    }

    // الشكل الأفقي بيدّي الاسم سطرين والآية سطر واحد. لو أي واحد فيهم مش
    // داخل، الشكل الأفقي غلط **بالقياس** مش بعتبة رقمية — فالتحويل للشكل
    // المكدّس. العتبة كانت هتفشل مع أول اسم مختلف أو أول عرض مختلف.
    final nameRow = measure(reciterName, nameStyle, horizontalTextWidth);
    final statusRow = measure(statusLine, statusStyle, horizontalTextWidth);
    final nameLinesH = (nameRow.natural / horizontalTextWidth).ceil();
    final statusLinesH = (statusRow.natural / horizontalTextWidth).ceil();
    final stacked = nameLinesH > 2 || statusLinesH > 1;
    final nameLines = stacked ? 2 : nameLinesH.clamp(1, 2);
    final statusLines = stacked ? 2 : 1;

    // الارتفاع محسوب من نفس القياس (مفيش IntrinsicHeight ولا LayoutBuilder:
    // الأول بيرمي مع الأبناء المرنة، والتاني ما بيدعمش الأبعاد الجوهرية).
    final stackedName = measure(reciterName, nameStyle, stackedTextWidth);
    final stackedStatus = measure(statusLine, statusStyle, stackedTextWidth);
    final rowName = measure(reciterName, nameStyle, horizontalTextWidth);
    final rowStatus = measure(statusLine, statusStyle, horizontalTextWidth);
    final blockHeight = stacked
        ? stackedName.height + 2 + stackedStatus.height
        : rowName.height + 2 + rowStatus.height;
    // حشوة ٦ فوق و٩ تحت (٩ = ٧ للشريط + ٢ ارتفاعه)، وأعلى تحكم ٤٨.
    final controlsHeight = onRepeat != null ? 48.0 : 40.0;
    final contentHeight = stacked
        ? blockHeight + 6 + controlsHeight
        : (blockHeight + (narrow ? 6 : 0) > controlsHeight
            ? blockHeight + (narrow ? 6 : 0)
            : controlsHeight);
    final cardHeight =
        (6 + contentHeight + 9) > height ? (6 + contentHeight + 9) : height;

    Widget bar(double value) => LinearProgressIndicator(
          value: value,
          minHeight: 2,
          backgroundColor: colors.outlineVariant,
          valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
        );

    final nameText = Text(
      reciterName,
      maxLines: nameLines,
      overflow: TextOverflow.ellipsis,
      style: nameStyle,
    );
    final statusText = Text(
      statusLine,
      maxLines: statusLines,
      overflow: TextOverflow.ellipsis,
      style: statusStyle,
    );

    final repeatButton = onRepeat == null
        ? const SizedBox.shrink()
        : (repeatTimesListenable == null
            ? _RepeatButton(times: repeatTimes, onTap: onRepeat!)
            : ValueListenableBuilder<int>(
                valueListenable: repeatTimesListenable!,
                builder: (context, times, _) =>
                    _RepeatButton(times: times, onTap: onRepeat!),
              ));

    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SideButton(
          icon: Icons.skip_next,
          tooltip: 'الآية السابقة',
          onTap: onPrevious,
        ),
        SizedBox(width: gap),
        _PlayButton(playing: playing, onTap: onPlayPause),
        SizedBox(width: gap),
        _SideButton(
          icon: Icons.skip_previous,
          tooltip: 'الآية التالية',
          onTap: onNext,
        ),
        if (onRepeat != null) ...[
          SizedBox(width: gap),
          repeatButton,
        ],
      ],
    );

    final textBlock = stacked
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [nameText, const SizedBox(height: 2), statusText],
          )
        : null;

    return SizedBox(
      height: cardHeight,
      child: Container(
          decoration: BoxDecoration(
            // سطح بـ.96 + حد بلون التمييز .14 + ظل 0 16 34.
            color: colors.surface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: colors.primary.withValues(alpha: 0.14)),
            boxShadow: <BoxShadow>[context.tarteelShadow],
          ),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 9),
                child: stacked
                    // مكدّس: النص بعرض الكارت كامل فوق، والأزرار تحته.
                    ? Column(
                        key: const ValueKey<String>('card-layout-stacked'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          textBlock!,
                          const SizedBox(height: 6),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: controls,
                          ),
                        ],
                      )
                    // أفقي: الأزرار على الشمال والنص على اليمين (RTL).
                    : Row(
                        key: const ValueKey<String>('card-layout-row'),
                        children: [
                          controls,
                          const SizedBox(width: TarteelTokens.spaceMd),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                  vertical: narrow ? 3 : 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  nameText,
                                  const SizedBox(height: 2),
                                  statusText,
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
              // شريط التقدّم: ٢dp، حاشية ١٢ من الجانبين، على ٧ من تحت، من اليمين.
              Positioned(
                left: 12,
                right: 12,
                bottom: 7,
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: SizedBox(
                    height: 2,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(1),
                      child: progressListenable == null
                          ? bar(progress.clamp(0, 1))
                          : ValueListenableBuilder<double>(
                              valueListenable: progressListenable!,
                              builder: (context, value, _) =>
                                  bar(value.clamp(0, 1)),
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
    );
  }
}

/// زرار التكرار: بيعرض الحالة (٣ · ٥ · ١٠ · ∞) بلون التمييز لما يكون شغّال.
///
/// زرار من غير ما تقرا حالته = المستخدم مش عارف إن التكرار مفعّل غير لو
/// افتكر إنه ضبطه.
class _RepeatButton extends StatelessWidget {
  const _RepeatButton({required this.times, required this.onTap});

  final int times;
  final VoidCallback onTap;

  /// النص اللي بيتعرض: فاضي لما التكرار مقفول، و∞ لبلا نهاية.
  static String labelFor(int times) {
    if (times == 0) return '';
    if (times < 0) return '∞';
    return arabicDigits(times);
  }

  static String tooltipFor(int times) {
    if (times == 0) return 'تكرار الآية';
    if (times < 0) return 'تكرار الآية بلا نهاية';
    return 'تكرار الآية ${arabicDigits(times)} مرات';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final active = times != 0;
    final color = active ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      label: tooltipFor(times),
      child: Tooltip(
        message: tooltipFor(times),
        child: InkResponse(
          onTap: onTap,
          radius: 22,
          child: SizedBox(
            // ٤٨×٤٨: حد أدنى لمس، والمقاس بيتقاس من الشجرة مش من الطلب.
            width: 48,
            height: 48,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.repeat, size: 21, color: color),
                const SizedBox(height: 1),
                SizedBox(
                  // ١٣dp مش ١٢: العدّاد بقى ١١px (قرار ١٦ ديسمبر ٢٠٢٦ — العدّاد
                  // حالة بيقراها المستخدم، مش ديكور زي رقم الحاشية)، وصندوق
                  // ١٢dp كان بيقصّه. الصندوق كبر مش الرقم صغر.
                  height: 13,
                  child: Text(
                    labelFor(times),
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 11,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.playing, required this.onTap});

  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: playing ? 'إيقاف التلاوة' : 'تشغيل التلاوة',
      child: InkResponse(
        onTap: onTap,
        radius: ReadingPlayerCard.playButtonSize / 2,
        child: Container(
          width: ReadingPlayerCard.playButtonSize,
          height: ReadingPlayerCard.playButtonSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // شغّال: دائرة ممتلئة. موقوف: شفافة بحد ١٫٥dp.
            color: playing ? colors.primary : Colors.transparent,
            border:
                playing ? null : Border.all(color: colors.primary, width: 1.5),
            // تمويه ١٠ وإزاحة ٢ مش ١٦ و٤: التوهّج الكبير كان بيخرج من
            // الكارت ويتقصّ على حدّه. بالقياس ده بيسيب ٢dp جوه الحد.
            boxShadow: playing
                ? [
                    BoxShadow(
                      color: colors.primary.withValues(alpha: 0.30),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Icon(
            playing ? Icons.pause : Icons.play_arrow,
            size: 22,
            color: playing ? colors.onPrimary : colors.primary,
          ),
        ),
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 16,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(icon, size: 20, color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}

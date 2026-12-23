import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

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

  /// الارتفاع الفعلي للكارت بعد التخطيط.
  ///
  /// مش رقم ثابت: الكارت بياخد ارتفاعه من محتواه، وعند تكبير خط النظام
  /// بيتحوّل لتخطيط فوق بعضه فبيطول. الصفحة بتقرا الرقم ده عشان تسيب
  /// مساحة النص تحته — القيمة الابتدائية هي الحد الأدنى (٧٠).
  static final ValueNotifier<double> measuredHeight =
      ValueNotifier<double>(height);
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
  /// (`_NameText`) مش بتصغير الخط.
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

  /// هل النص بيدخل في [width] سطور [maxLines] **بحجمه الحقيقي**؟
  ///
  /// القياس بـ`TextPainter` بنفس الستايل ونفس `TextScaler` بتاع النظام،
  /// و`didExceedMaxLines` هي اللي بتقول «هيتقصّ» — مش معادلة عرض مقدّرة.
  static bool _fitsWithin(
    BuildContext context,
    String text,
    TextStyle style,
    double width,
    int maxLines,
  ) {
    if (!width.isFinite || width <= 0) return false;
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: maxLines,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final fits = !painter.didExceedMaxLines;
    painter.dispose();
    return fits;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget bar(double value) => LinearProgressIndicator(
          value: value,
          minHeight: 2,
          backgroundColor: colors.outlineVariant,
          valueColor: AlwaysStoppedAnimation<Color>(colors.primary),
        );
    // عرض الشاشة بيحدد إن كنا على شاشة ضيقة (٣٢٠): وقتها بناخد الفراغات
    // (حشوة ١٦→١٢ وفراغات ٨→٤) عشان بلوك النص يبقى له هامش حقيقي.
    final screenWidth = MediaQuery.sizeOf(context).width;
    final narrow = screenWidth <= 332;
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

    final repeatWidget = onRepeat == null
        ? null
        : (repeatTimesListenable == null
            ? _RepeatButton(times: repeatTimes, onTap: onRepeat!)
            : ValueListenableBuilder<int>(
                valueListenable: repeatTimesListenable!,
                builder: (context, times, _) =>
                    _RepeatButton(times: times, onTap: onRepeat!),
              ));

    // **حد أدنى** مش ارتفاع ثابت: الارتفاع بيجي من محتوى الكارت في التخطيط
    // العادي (قيد عمودي سايب من الأب)، مش من معادلة ومش من `IntrinsicHeight`
    // (اللي بيغلط مع الأبناء المرنين).
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: _ReportSize(
        onSize: (size) {
          if (ReadingPlayerCard.measuredHeight.value != size.height) {
            ReadingPlayerCard.measuredHeight.value = size.height;
          }
        },
        child: Container(
        decoration: BoxDecoration(
          // سطح بـ.96 + حد بلون التمييز .14 + ظل 0 16 34.
          color: colors.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: colors.primary.withValues(alpha: 0.14)),
          boxShadow: <BoxShadow>[context.tarteelShadow],
        ),
        // `LayoutBuilder` هنا مش جوه قياس أبعاد جوهرية (مفيش
        // `IntrinsicHeight` خلاص)، فبياخد العرض الحقيقي المتاح.
        child: LayoutBuilder(
          builder: (context, constraints) {
            // لو الأب مش محدد العرض (عمود/تمركز)، بناخد عرض الشاشة — نفس
            // اللي الكارت بيتحسب عليه في الصفحة.
            final innerWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.sizeOf(context).width;
            final contentWidth = innerWidth - hPad * 2;
            final buttonsWidth = 32 +
                gap +
                playButtonSize +
                gap +
                32 +
                (onRepeat != null ? gap + 48 : 0);
            final textWidth = contentWidth - buttonsWidth - TarteelTokens.spaceMd;
            // القرار من القياس الفعلي: الاسم لازم يدخل في سطرين (التخطيط
            // الأفقي المعتمد على ٣٢٠)، وسطر الحالة في سطر واحد. لو أي واحد
            // فيهم هيتقصّ → التخطيط فوق بعضه.
            final nameOneLine =
                _fitsWithin(context, reciterName, nameStyle, textWidth, 1);
            final fits = textWidth > 0 &&
                (nameOneLine ||
                    _fitsWithin(context, reciterName, nameStyle, textWidth, 2)) &&
                _fitsWithin(context, statusLine, statusStyle, textWidth, 1);

            final controls = <Widget>[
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
              if (repeatWidget != null) ...[
                SizedBox(width: gap),
                repeatWidget,
              ],
            ];

            final textBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                // سطرين كحد أقصى بنفس الحجم — مش تصغير ومش قص.
                Text(
                  reciterName,
                  // سطر واحد لو دخل (الشكل المعتمد)، وسطرين لو محتاج —
                  // والتحوّل للتخطيط التاني لو حتى السطرين ما دخلوش.
                  maxLines: nameOneLine ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: nameStyle,
                ),
                const SizedBox(height: 2),
                Text(
                  statusLine,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: statusStyle,
                ),
              ],
            );

            final Widget content;
            if (fits) {
              // التخطيط الأفقي: الأزرار والاسم في صف واحد (زي ما كان).
              content = Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 6),
                child: Row(
                  children: [
                    ...controls,
                    const SizedBox(width: TarteelTokens.spaceMd),
                    Expanded(child: textBlock),
                  ],
                ),
              );
            } else {
              // التخطيط فوق بعضه: النص بحجمه الحقيقي فوق، والأزرار تحته،
              // وشريط التقدّم تحت الأزرار (زي التخطيط الأفقي).
              content = Padding(
                padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    textBlock,
                    const SizedBox(height: 8),
                    Row(mainAxisSize: MainAxisSize.min, children: controls),
                  ],
                ),
              );
            }

            return Stack(
              children: [
                content,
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
            );
          },
        ),
        ),
      ),
    );
  }
}

/// بيبلّغ عن مقاس ابنه بعد كل تخطيط — من غير `setState` جوه التخطيط.
class _ReportSize extends SingleChildRenderObjectWidget {
  const _ReportSize({required this.onSize, required Widget super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReportSize(onSize);

  @override
  void updateRenderObject(
      BuildContext context, covariant _RenderReportSize renderObject) {
    renderObject.onSize = onSize;
  }
}

class _RenderReportSize extends RenderProxyBox {
  _RenderReportSize(this.onSize);

  ValueChanged<Size> onSize;

  @override
  void performLayout() {
    super.performLayout();
    final size = this.size;
    SchedulerBinding.instance.addPostFrameCallback((_) => onSize(size));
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
          // حد أدنى ٤٨×٤٨ للمس، والارتفاع **بياخده من محتواه**: صندوق ١٣dp
          // ثابت كان بيقصّ العدّاد لما خط النظام يكبر (مقيس على ٣٠٠٪: الرقم
          // بيطلع مقصوص). الحد الأدنى بس، مش مقاس ثابت.
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.repeat, size: 21, color: color),
                  const SizedBox(height: 1),
                  Text(
                    labelFor(times),
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 11,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: color,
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


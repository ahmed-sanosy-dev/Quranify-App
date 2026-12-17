/// المكوّنات المشتركة لشاشات «B» — منقولة من «لغة الأسطح» في سبِك التصميم §٢٧
/// ومكوّنات الفريمات (`tcss.py`)، مش أرقام مخترعة.
///
/// كل حاجة بصرية بتقرا من `context.tarteelPalette` أو `TarteelTokens`، فمفيش
/// لون مكتوب في شاشة.
///
/// **الخط:** نص الواجهة بخط التطبيق المعلن `TarteelTokens.bodyFontFamily`
/// (IBM Plex Sans Arabic) والعناوين بخط العناوين، ونص القرآن والأحاديث
/// بـ`TarteelTokens.quranFontFamily` (Amiri). الفريمات مرسومة بخط Cairo وCairo
/// مش معلن في `pubspec`، فأي «يدخل ولا لأ» بيتقاس هنا بالخط الحقيقي مش بنقل
/// رقم من الفريم.
library;

import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// أقل مساحة لمس مقبولة لأي عنصر بيتداس (§٤ في السبِك).
const double kSbMinTapTarget = 48;

/// ارتفاع صف في الحاويات المجمِّعة (§٢٧: الصف ٥٢dp).
const double kSbRowHeight = 52;

/// ارتفاع صف الإذاعة — أطول من الصف العادي لأن فيه زر تشغيل ٤٠dp.
const double kSbStationRowHeight = 62;

/// نصف قطر حاوية داخل الصفحة. المقياس ثلاثة: ١٦ حاوية · ٢٠ سطح عائم ·
/// ٢٢ شريط التنقل. **١٨ ملغى** فمفيش رقم رابع.
const double kSbCardRadius = 16;

/// نصف قطر السطح العائم (الورقة السفلية).
const double kSbFloatingRadius = 20;

/// صندوق الحالات المشترك: الفراغ والتحميل والخطأ بنفس الارتفاع، عشان القايمة
/// اللي بتوصل بعد التحميل ما تزحزحش الشاشة.
const double kSbStateBoxHeight = 168;

/// حالات كل شاشة: تحميل · محتوى · فاضي · خطأ.
enum SbPhase { loading, ready, empty, error }

// ————————————————————————— أنماط النص —————————————————————————

/// عنوان الشاشة: ١٩/٧٠٠ (§٢٧ «رأس الصفحة»).
TextStyle sbHeadline(BuildContext context) => TextStyle(
      fontFamily: TarteelTokens.headingFontFamily,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      height: 1.25,
      color: context.tarteelPalette.text,
    );

/// سطر تحت العنوان: ١١٫٥/٥٠٠ خافت.
TextStyle sbSubtitle(BuildContext context) => TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: context.tarteelPalette.mutedOn(context.tarteelPalette.background),
    );

/// عنوان قسم: ١١/٧٠٠ بتباعد ٠٫٤، بلا خط تحته ولا أيقونة.
TextStyle sbSectionLabel(BuildContext context, {Color? color}) => TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
      height: 1.4,
      color: color ?? context.tarteelPalette.secondaryText,
    );

TextStyle sbBody(BuildContext context, {double size = 13.5, Color? color}) =>
    TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: size,
      height: 1.55,
      color: color ?? context.tarteelPalette.text,
    );

/// سطر شرحي: ١١px — الحد الأدنى لأي كلمة عربية في التطبيق.
TextStyle sbCaption(BuildContext context, {Color? color}) => TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 11,
      fontWeight: FontWeight.w600,
      height: 1.5,
      color: color ?? context.tarteelPalette.secondaryText,
    );

/// **نص مصحف بس** — Amiri دايمًا، وارتفاع سطر واسع للتشكيل.
///
/// ١٧ ديسمبر ٢٠٢٦: كان مستخدم على كارت «آية اليوم» في الرئيسية كمان،
/// وAmiri ساب الحركات طايرة هناك (اتقاس: نفس النص بـAmiri متزحزح، وبخط
/// النصوص راكب). فالاسم ده بقى **للنص المصحف فقط**، وأي حاجة تانية تاخد
/// `sbVerseCard` أو `sbHadithBody`.
TextStyle sbQuran(BuildContext context, {double size = 17}) => TextStyle(
      fontFamily: TarteelTokens.quranFontFamily,
      fontSize: size,
      height: 2.0,
      color: context.tarteelPalette.text,
    );

/// متن الحديث: خط **النصوص** مش خط المصحف.
///
/// كان `sbQuran` (Amiri) — وAmiri بيشكّل الحركات على ترتيب المصحف، فالنص
/// الحديثي بيطلع حركاته **متزحزحة** عن الحروف. اتقاس بصورتين في نفس الظرف
/// (`/downloads/hadith-compare.png` بـIBM Plex — سليم،
/// `/downloads/hadith-compare-amiri.png` بـAmiri — متزحزح في **الاتنين**،
/// مش التاني بس). الحديث مش نص قرآني، فمالوش معنى يتعرض بخط المصحف.
TextStyle sbHadithBody(BuildContext context, {double size = 17}) => TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: size,
      height: 1.9,
      color: context.tarteelPalette.text,
    );

/// آية على كارت (مش صفحة مصحف): خط النصوص، والحركات بتركب على الحروف.
///
/// الفرق عن `sbQuran`: ده للنص اللي بيتعرض في واجهة عادية — كارت الرئيسية.
/// صفحة المصحف بتفضل بخطها (`sbQuran`).
TextStyle sbVerseCard(BuildContext context, {double size = 17}) => TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: size,
      height: 1.9,
      color: context.tarteelPalette.text,
    );

// ————————————————————————— الهيكل —————————————————————————

/// هيكل الشاشة: خلفية + رأس + محتوى.
///
/// الرأس جزء من الجسم مش `AppBar`: عنوان ١٩ وسطر تحته ١١٫٥ — و`AppBar`
/// بيحط عنوان واحد بس في المنتصف بارتفاع مختلف عن لغة الأسطح.
class SbScreen extends StatelessWidget {
  const SbScreen({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.actions = const <Widget>[],
    required this.child,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceMd,
                TarteelTokens.spaceXs,
                TarteelTokens.spaceMd,
                9,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (onBack != null) ...<Widget>[
                    SbIconButton(
                      icon: Icons.arrow_back,
                      tooltip: SbStrings.back,
                      onPressed: onBack,
                    ),
                    const SizedBox(width: TarteelTokens.spaceXs),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: sbHeadline(context),
                        ),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: sbSubtitle(context),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// زر أيقونة بمساحة لمس ٤٨×٤٨ مهما كان حجم الأيقونة (§٤).
class SbIconButton extends StatelessWidget {
  const SbIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final bool enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onPressed,
          radius: kSbMinTapTarget / 2,
          child: SizedBox(
            width: kSbMinTapTarget,
            height: kSbMinTapTarget,
            child: Center(
              child: Icon(
                icon,
                size: 20,
                color: color ?? (enabled ? palette.text : palette.secondaryText),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// حقل بحث بارتفاع ٤٨ على الأقل.
class SbSearchField extends StatelessWidget {
  const SbSearchField({
    super.key,
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.onClear,
  });

  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kSbMinTapTarget),
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          textAlignVertical: TextAlignVertical.center,
          style: sbBody(context, size: 12.5),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: sbBody(
              context,
              size: 12.5,
              color: palette.secondaryText,
            ),
            prefixIcon:
                Icon(Icons.search, size: 18, color: palette.secondaryText),
            prefixIconConstraints: const BoxConstraints(
              minWidth: kSbMinTapTarget,
              minHeight: kSbMinTapTarget,
            ),
            suffixIcon: controller.text.isEmpty || onClear == null
                ? null
                : SbIconButton(
                    icon: Icons.close,
                    tooltip: SbStrings.searchClear,
                    onPressed: onClear,
                  ),
            filled: true,
            fillColor: palette.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceMd,
              vertical: TarteelTokens.spaceSm,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(kSbCardRadius),
              borderSide: BorderSide(color: palette.lineColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(kSbCardRadius),
              borderSide: BorderSide(color: palette.accent, width: 1.6),
            ),
          ),
        ),
      ),
    );
  }
}

/// حقل بحث **كمدخل** مش إدخال: بيبان زي حقل البحث ويفتح شاشة البحث.
///
/// الفريم بيرسمه `div` مش `input` (`.as-search` · `.sh-search`)، ولما البحث
/// ليه شاشة تانية، حقل إدخال بيكتب ومش بيدوّر = وعد مش متحقق. الهدف ٤٨dp.
class SbSearchButton extends StatelessWidget {
  const SbSearchButton({
    super.key,
    required this.hint,
    required this.onTap,
  });

  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final bool enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: hint,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(kSbCardRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: kSbMinTapTarget),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kSbCardRadius),
              border: Border.all(color: palette.lineColor),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.search, size: 18, color: palette.secondaryText),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: sbBody(
                      context,
                      size: 12.5,
                      color: enabled ? palette.secondaryText : palette.secondaryText,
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

/// الحاوية المجمِّعة: سطح واحد بنصف قطر ١٦، والصفوف جوّه مسطّحة بفواصل.
///
/// ممنوع شكلان للصف في التطبيق: كل الصفوف هنا بتاخد شكلها من [SbRow]،
/// والحاوية هي اللي ليها حد، مش كل صف.
class SbGroup extends StatelessWidget {
  const SbGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        border: Border.all(color: palette.lineColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            children[i],
            if (i != children.length - 1)
              Divider(height: 1, thickness: 1, color: palette.lineColor),
          ],
        ],
      ),
    );
  }
}

/// صف واحد: اسم + وصف، وعنصر واحد قابل للدوس (قرص أو سهم أو زر تشغيل).
///
/// الحالة الخاملة بتتلوّن: الصف كله بيتغطى بطبقة سطح باهتة، مش النص بس
/// بيبقى رمادي.
class SbRow extends StatelessWidget {
  const SbRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.highlighted = false,
    this.minHeight = kSbRowHeight,
    this.semanticLabel,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// الصف بيمثّل الحاجة الشغّالة دلوقتي (الإذاعة اللي بتتسمع، السورة الأخيرة).
  final bool highlighted;

  final double minHeight;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final bool enabled = onTap != null;
    final Color titleColor = highlighted
        ? palette.accent
        : enabled
            ? palette.text
            : palette.secondaryText;

    final Widget content = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      color: highlighted
          ? palette.accent.withValues(alpha: TarteelTokens.accentWashOpacity)
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: TarteelTokens.spaceSm,
      ),
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading!,
            const SizedBox(width: 9),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: sbBody(context, size: 13.5, color: titleColor)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: sbCaption(context),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 9),
            trailing!,
          ],
        ],
      ),
    );

    return Semantics(
      button: enabled,
      enabled: enabled,
      label: semanticLabel ?? title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: enabled ? content : Opacity(opacity: 0.6, child: content),
        ),
      ),
    );
  }
}

/// قرص ٢٧dp زي لغة الأسطح، والأيقونة جواه.
class SbDisc extends StatelessWidget {
  const SbDisc({super.key, required this.icon, this.color});

  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      width: 27,
      height: 27,
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: TarteelTokens.accentWashOpacity),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 15, color: color ?? palette.accent),
    );
  }
}

/// زر رئيسي بارتفاع ٤٦ (نفس `.cta` في الفريم).
class SbPrimaryButton extends StatelessWidget {
  const SbPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kSbMinTapTarget),
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccentColor,
          minimumSize: const Size(kSbMinTapTarget * 2, kSbMinTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 26),
          textStyle: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        icon: icon == null ? null : Icon(icon, size: 17),
        label: Text(label),
      ),
    );
  }
}

/// زر ثانوي (`.cta.ghost`): سطح خفيف بلا تعبئة تمييز.
class SbGhostButton extends StatelessWidget {
  const SbGhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kSbMinTapTarget),
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.secondaryText,
          // `.cta.ghost` في الفريم: غسيل خفيف على السطح، مش سطح مرتفع كامل —
          // وإلا الزرار الثانوي بيتقري أساسي.
          backgroundColor: palette.text.withValues(alpha: 0.05),
          side: BorderSide(color: palette.text.withValues(alpha: 0.09)),
          minimumSize: const Size(kSbMinTapTarget * 2, kSbMinTapTarget),
          padding: const EdgeInsets.symmetric(horizontal: 26),
          textStyle: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        icon: icon == null ? null : Icon(icon, size: 17),
        label: Text(label),
      ),
    );
  }
}

// ————————————————————————— الحالات الأربعة —————————————————————————

/// تحميل: هيكل بنفس تخطيط المحتوى النهائي، مش دايرة في نص الشاشة.
class SbLoadingView extends StatelessWidget {
  const SbLoadingView({super.key, this.rows = 4, this.rowHeight = kSbRowHeight});

  final int rows;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Semantics(
      label: SbStrings.loading,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        // الهيكل بياخد عرض المحتوى النهائي: العمود من غير stretch بيقلّص
        // الصفوف لعرض محتواها فتبان بطاقات صغيرة في النص.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < rows; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: TarteelTokens.spaceXs),
              child: Container(
                height: rowHeight,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(kSbCardRadius),
                  border: Border.all(color: palette.lineColor),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SbSkeletonBar(
                      width: i.isEven ? 120 : 90,
                      height: 13,
                    ),
                    const SizedBox(height: 6),
                    _SbSkeletonBar(width: 64, height: 10),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SbSkeletonBar extends StatelessWidget {
  const _SbSkeletonBar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: palette.secondaryText.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }
}

/// فاضي: أيقونة ٧٤dp في بطاقة نصف قطر ٢٦ + سبب + عمل واحد.
class SbEmptyView extends StatelessWidget {
  const SbEmptyView({
    super.key,
    required this.title,
    required this.hint,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String hint;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return SbStateBox(
      icon: icon,
      title: title,
      hint: hint,
      tone: SbStateTone.accent,
      action: action,
    );
  }
}

/// خطأ: سبب بلغة المستخدم + زر واحد (+ بديل اختياري).
class SbErrorView extends StatelessWidget {
  const SbErrorView({
    super.key,
    required this.title,
    required this.hint,
    required this.onRetry,
    this.secondary,
  });

  final String title;
  final String hint;
  final VoidCallback onRetry;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    return SbStateBox(
      icon: Icons.cloud_off,
      title: title,
      hint: hint,
      tone: SbStateTone.danger,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SbPrimaryButton(
            label: SbStrings.retry,
            icon: Icons.refresh,
            onPressed: onRetry,
          ),
          if (secondary != null) ...<Widget>[
            const SizedBox(height: 9),
            secondary!,
          ],
        ],
      ),
    );
  }
}

/// نبرة صندوق الحالة: تمييز للفراغ، خطر للخطأ.
enum SbStateTone { accent, danger }

/// صندوق الحالات المشترك: ١٦٨dp، المحتوى موسّط جواه.
class SbStateBox extends StatelessWidget {
  const SbStateBox({
    super.key,
    required this.icon,
    required this.title,
    required this.hint,
    required this.tone,
    this.action,
  });

  final IconData icon;
  final String title;
  final String hint;
  final SbStateTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final Color toneColor =
        tone == SbStateTone.danger ? palette.danger : palette.accent;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kSbStateBoxHeight),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: 34,
            vertical: TarteelTokens.spaceMd,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: toneColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: toneColor.withValues(alpha: 0.22),
                  ),
                ),
                child: Icon(icon, size: 30, color: toneColor),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: TarteelTokens.spaceXs),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 290),
                child: Text(
                  hint,
                  textAlign: TextAlign.center,
                  style: sbBody(
                    context,
                    size: 12.5,
                    color: palette.mutedOn(palette.background),
                  ),
                ),
              ),
              if (action != null) ...<Widget>[
                const SizedBox(height: 20),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// يحمل بيانات شاشة ويحتفظ بحالتها، عشان رأس الشاشة يقدر يقول الحالة
/// («جارٍ الاتصال بالمحطات…» · «لا توجد محطات» · «تعذّر تشغيل البث»).
///
/// الشاشة بتحدد منين بتقرا ([loadData]) وإيه معنى «فاضي» ([isEmptyData]).
/// إعادة المحاولة بتعيد النداء من الأول — مفيش حالة مخزّنة قديمة بتفضل معروضة
/// على إنها جديدة.
mixin SbLoadMixin<W extends StatefulWidget, T> on State<W> {
  SbPhase sbPhase = SbPhase.loading;
  T? sbData;

  Future<T> loadData();

  bool isEmptyData(T value);

  /// بيتنادى أول ما البيانات توصل — الشاشة اللي عندها حالة محلية (زي عدّاد
  /// التسبيح) بتبدأ منها هنا، مش جوه `build`.
  void onDataLoaded(T value) {}

  @override
  void initState() {
    super.initState();
    reload();
  }

  /// إعادة التحميل من الأول. من زرار «حاول مرة أخرى» بيتنادى جوه `setState`.
  void reload() {
    sbPhase = SbPhase.loading;
    loadData().then((T value) {
      if (!mounted) return;
      setState(() {
        sbData = value;
        sbPhase = isEmptyData(value) ? SbPhase.empty : SbPhase.ready;
        onDataLoaded(value);
      });
    }).catchError((Object error) {
      if (!mounted) return;
      setState(() {
        sbData = null;
        sbPhase = SbPhase.error;
      });
    });
  }

  /// المحتوى الحالي، أو null لو الشاشة لسه ما وصلتش.
  T? get sbValue => sbData;
}

/// ورقة سفلية بتلزق في القاع، وارتفاعها على قد محتواها.
///
/// القاعدة: الورقة بتلزق في القاع والفاضي فوقها مش تحتها — عشان كده المحتوى
/// من فوق (`min`) والورقة بتاخد أقل ارتفاع يكفي.
class SbBottomSheet extends StatelessWidget {
  const SbBottomSheet({
    super.key,
    required this.title,
    required this.child,
    this.onClose,
  });

  final String title;
  final Widget child;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      key: const ValueKey<String>('sb-bottom-sheet'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.raisedSurface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(kSbFloatingRadius),
        ),
        border: Border.all(color: palette.lineColor),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, TarteelTokens.spaceSm, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: TarteelTokens.spaceXs),
                  decoration: BoxDecoration(
                    color: palette.secondaryText.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                  ),
                  if (onClose != null)
                    SbIconButton(
                      icon: Icons.close,
                      tooltip: SbStrings.asmaClose,
                      onPressed: onClose,
                    ),
                ],
              ),
              const SizedBox(height: TarteelTokens.spaceXs),
              Flexible(child: SingleChildScrollView(child: child)),
            ],
          ),
        ),
      ),
    );
  }
}

/// يفتح [SbBottomSheet] ملزوقة في القاع، والفاضي فوقها.
Future<void> showSbBottomSheet(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  final Size size = MediaQuery.sizeOf(context);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    // الورقة ملزوقة في القاع بارتفاع محتواها، وبحد أقصى ٧٠٪ من الشاشة:
    // الفاضي فوقها، مش تحتها.
    constraints: BoxConstraints(maxHeight: size.height * 0.7),
    builder: (BuildContext sheetContext) => SbBottomSheet(
      title: title,
      onClose: () => Navigator.of(sheetContext).pop(),
      child: child,
    ),
  );
}

/// قرص التشغيل ٤٠dp: شكل فقط، والصف كله هو الهدف.
/// قرص التشغيل ٤٠dp: شكل فقط، والصف كله هو الهدف (مساحة اللمس ٤٨+).
class SbPlayCircle extends StatelessWidget {
  const SbPlayCircle({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: TarteelTokens.accentWashOpacity),
        shape: BoxShape.circle,
        border: Border.all(
          color: palette.accent.withValues(
            alpha: TarteelTokens.accentWashBorderOpacity,
          ),
        ),
      ),
      child: Icon(Icons.play_arrow, size: 18, color: palette.accent),
    );
  }
}

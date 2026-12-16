import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/tarteel_shadow.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// لغة الأسطح: القطع اللي بتتبني منها الأربعتاشر شاشة.
///
/// ١٦ ديسمبر ٢٠٢٦ — من ألواح التصميم، والمقاسات دي محسوبة من الألواح:
///   • رأس صفحة: عنوان ١٩/٧٠٠، سطر تحت ١١ خافت، من غير مدينة ومن غير عدّاد.
///   • صف: ارتفاع ٥٢، قرص ٢٧، خط فاصل ١dp.
///   • كارت محتوى: نصف قطر ١٨، سطح + خط فاصل + ظل الثيم.
///   • رأس قسم: ١٠٫٥/٧٠٠ خافت، من غير خط ومن غير أيقونة.
///   • حالات فاضية/تحميل/خطأ: صندوق واحد ١٦٨ لكل التلاتة — الهدف إن القائمة
///     لما توصل ما تزقّش الشاشة.
///
/// أنصاف الأقطار تلات قيم بس: ١٨ كارت محتوى، ٢٠ كارت قراءة، ٢٢ كروم عائم.
/// أي سطح جديد بيقع في واحدة منهم، ومفيش قيمة رابعة.
///
/// كل القطع بتقرا من الثيم (`context.tarteelPalette`) — مفيش لون مكتوب بإيد.
class SurfaceTokens {
  const SurfaceTokens._();

  static const double pageTitleSize = 19;
  static const double pageSubtitleSize = 11;
  static const double rowHeight = 52;
  static const double rowDisc = 27;
  static const double hairline = 1;
  static const double sectionHeaderSize = 11;
  static const double stateBoxHeight = 168;
  static const double stateIconTile = 44;
  static const double stateTitleSize = 13.5;
  static const double stateLineSize = 11;

  /// أنصاف الأقطار بالوظيفة، مش بالحجم (قرار المراجعة ١٦ ديسمبر ٢٠٢٦):
  ///
  /// * **١٦** — أي حاوية جوّه الصفحة: `SurfaceGroup`، بطاقات الثيم،
  ///   بطاقات المحتوى. ١٨ اتشال من التطبيق كله.
  /// * **٢٠** — أي سطح عائم فوق المحتوى: كارت الجولة، بطاقة خيارات الآية،
  ///   كارت المشغّل.
  /// * **٢٢** — شريط التنقل بس.
  static const double radiusGroup = 16;
  static const double radiusContent = 16;
  static const double radiusReading = 20;
  static const double radiusChrome = 22;
}

/// رأس صفحة: عنوان وسطر تحت، على اليمين في RTL.
class SurfacePageHeader extends StatelessWidget {
  const SurfacePageHeader({
    super.key,
    required this.title,
    this.subtitle,
  });

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: SurfaceTokens.pageTitleSize,
            fontWeight: FontWeight.w700,
            color: palette.text,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: SurfaceTokens.pageSubtitleSize,
              color: palette.secondaryText,
            ),
          ),
        ],
      ],
    );
  }
}

/// صف: قرص + عنوان + سطر تحت، وخط فاصل تحته.
class SurfaceRow extends StatelessWidget {
  const SurfaceRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.drawDivider = true,
    this.titleColor,
    this.subtitleColor,
    this.badge,
    this.titleBadge,
  });

  final String title;
  final String? subtitle;

  /// محتوى القرص (رقم أو أيقونة). القرص نفسه بيتعمل هنا بمقاسه الثابت.
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// الخط تحت الصف. **خاصية مش variant**: الصف واحد في كل التطبيق (٥٢ +
  /// قرص ٢٧)، والخط بيتشال على آخر صف في المجموعة بس.
  final bool drawDivider;

  /// ألوان النص لما الصف بيحمل حالة (§٢٢: منقضي/قادم/عادي).
  ///
  /// `null` = الدور الافتراضي (`text.primary` للعنوان و`text.secondary`
  /// للقيمة). الصف هو نفسه، والحالة هي اللي بتلوّنه — مش نسخة تانية منه.
  final Color? titleColor;
  final Color? subtitleColor;

  /// لافتة صغيرة جانب القيمة (زي «القادمة»). الصف ما بيعرفش معناها.
  final Widget? badge;

  /// لافتة **جنب الاسم** لا جنب القيمة.
  ///
  /// ١٦ ديسمبر ٢٠٢٦: «القادمة» كانت جنب سويتش الأذان (فرق ٥٠px) وبعيدة عن
  /// الاسم (~٢٢٠px)، فكانت بتتقرأ وصفًا للسويتش مش للصف. اللافتة بتقول حاجة
  /// عن الصلاة، والسويتش بيقول حاجة عن صوت المستخدم.
  final Widget? titleBadge;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final row = SizedBox(
      height: SurfaceTokens.rowHeight,
      child: Row(
        children: [
          if (leading != null) ...[
            Container(
              width: SurfaceTokens.rowDisc,
              height: SurfaceTokens.rowDisc,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.accent.withValues(
                  alpha: TarteelTokens.accentWashOpacity,
                ),
              ),
              child: leading,
            ),
            const SizedBox(width: TarteelTokens.spaceSm),
          ],
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ارتفاع السطر مثبّت: الصف ٥٢dp بس، والنص الافتراضي بيرتفع
                // بـ١٫٤ فالعنوان + السطر بيعدّوا ٥٢ بـ٦px (مقاس على شاشة
                // المواقيت). maxLines=1 مع ellipsis عشان القيمة الطويلة
                // تتقصّر بدل ما تفيض.
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: TarteelTokens.bodyFontFamily,
                          fontSize: 14,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                          color: titleColor ?? palette.text,
                        ),
                      ),
                    ),
                    if (titleBadge != null) ...[
                      const SizedBox(width: TarteelTokens.spaceXs),
                      titleBadge!,
                    ],
                  ],
                ),
                // القيمة هي المعلومة، والعنوان هو التسمية: العنوان بيتقصّر
                // بـellipsis، والقيمة بتلف سطرين قبل أي قص. قص «رابطة العالم
                // الإسلامي» عند «الإسلا…» بيسيب المستخدم مش عارف هو على أي
                // طريقة حساب (مراجعة ١٦ ديسمبر ٢٠٢٦).
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 11,
                      height: 1.25,
                      color: subtitleColor ?? palette.secondaryText,
                    ),
                  ),
              ],
            ),
          ),
          if (badge != null) ...[
            badge!,
            const SizedBox(width: TarteelTokens.spaceXs),
          ],
          // القيمة الطويلة (اسم قارئ، اسم ناشر) بتاخد المتاح وتقصّر بـ
          // ellipsis بدل ما تزقّ الصف برة ٣٩٠.
          if (trailing != null) Flexible(child: trailing!),
        ],
      ),
    );
    // الصف كله هدف لمس (٥٢dp) — من غيره الصف بيبان زرار ومابيتضغطش.
    final tappable = onTap == null ? row : InkWell(onTap: onTap, child: row);
    if (!drawDivider) return tappable;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        tappable,
        Container(height: SurfaceTokens.hairline, color: palette.lineColor),
      ],
    );
  }
}

/// كارت محتوى: سطح + خط فاصل + ظل الثيم، بنصف قطر ١٦ (حاوية جوّه الصفحة).
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      padding: padding ?? const EdgeInsets.all(TarteelTokens.spaceMd),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SurfaceTokens.radiusContent),
        border: Border.all(color: palette.lineColor),
        // الظل من المعادلة على خلفية الثيم، مش رقم مكتوب.
        boxShadow: <BoxShadow>[context.tarteelShadow],
      ),
      child: child,
    );
  }
}

/// مجموعة صفوف: سطح + حد + نصف قطر ١٦، بتكدّس صفوف **مسطّحة** جوّاها.
///
/// ١٦ ديسمبر ٢٠٢٦ — قرار المراجعة: مفيش صف بحالتين (`flat` / `contained`).
/// الصف واحد في كل التطبيق (٥٢ + قرص ٢٧ + خط ١)، والتجميع بيجي من الحاوية:
/// الحدود ملك المجموعة، والفواصل ملك الصفوف. آخر صف بيتنادى بـ
/// `drawDivider: false` فما يبقاش فيه خط مضاعف عند حافة المجموعة.
class SurfaceGroup extends StatelessWidget {
  const SurfaceGroup({super.key, required this.children, this.padding});

  /// صفوف مسطّحة. اللي مش صف (زي فاصل أو عنوان) بيتحط زي ما هو.
  final List<Widget> children;

  /// بادينج جوّه الحاوية (مش برّاها): الصفوف والفواصل بيتقاصّوا من الحد.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(SurfaceTokens.radiusGroup),
        border: Border.all(color: palette.lineColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: padding ?? EdgeInsets.zero,
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

/// رأس قسم: ١٠٫٥/٧٠٠ خافت، من غير خط ومن غير أيقونة.
class SurfaceSectionHeader extends StatelessWidget {
  const SurfaceSectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Text(
      title,
      style: TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: SurfaceTokens.sectionHeaderSize,
        fontWeight: FontWeight.w700,
        color: palette.secondaryText,
        letterSpacing: 0.2,
      ),
    );
  }
}

/// الحالات التلاتة في صندوق واحد بارتفاع ١٦٨.
///
/// السبب: القائمة لما توصل بعد التحميل ما تزقّش الشاشة. التحميل بياخد نفس
/// المساحة بالظبط، والصندوق نفسه في التلات حالات.
class SurfaceStateBox extends StatelessWidget {
  const SurfaceStateBox({
    super.key,
    required this.icon,
    required this.title,
    this.line,
    this.actionLabel,
    this.onAction,
    this.loading = false,
  });

  /// حالة المفضلة الفاضية — النصوص النهائية من التصميم.
  factory SurfaceStateBox.emptyFavorites(BuildContext context, {Key? key}) {
    final l10n = AppLocalizations.of(context);
    return SurfaceStateBox(
      key: key,
      icon: Icons.bookmark_border,
      title: l10n.surfaceEmptyFavoritesTitle,
      line: l10n.surfaceEmptyFavoritesLine,
    );
  }

  /// حالة التحميل: نفس الصندوق ونفس الارتفاع، سبينر مش ساعة.
  factory SurfaceStateBox.loading(BuildContext context, {Key? key}) {
    final l10n = AppLocalizations.of(context);
    return SurfaceStateBox(
      key: key,
      icon: Icons.hourglass_empty,
      title: l10n.surfaceLoadingTitle,
      loading: true,
    );
  }

  /// حالة الخطأ: السبب بكلام المستخدم، زرار واحد، والزرار **جوّه** الصندوق
  /// فما بيكبّرش.
  factory SurfaceStateBox.error(BuildContext context,
      {Key? key, required VoidCallback onRetry}) {
    final l10n = AppLocalizations.of(context);
    return SurfaceStateBox(
      key: key,
      icon: Icons.sync_problem,
      title: l10n.surfaceErrorTitle,
      line: l10n.surfaceErrorBody,
      actionLabel: l10n.surfaceErrorRetry,
      onAction: onRetry,
    );
  }

  final IconData icon;
  final String title;
  final String? line;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return SizedBox(
      height: SurfaceTokens.stateBoxHeight,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: SurfaceTokens.stateIconTile,
              height: SurfaceTokens.stateIconTile,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                color: palette.accent.withValues(
                  alpha: TarteelTokens.accentWashOpacity,
                ),
              ),
              child: loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: palette.accent,
                      ),
                    )
                  : Icon(icon, size: 20, color: palette.accent),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: SurfaceTokens.stateTitleSize,
                fontWeight: FontWeight.w700,
                color: palette.text,
              ),
            ),
            if (line != null) ...[
              const SizedBox(height: 2),
              Text(
                line!,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: SurfaceTokens.stateLineSize,
                  color: palette.secondaryText,
                ),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: TarteelTokens.spaceXs),
              FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: palette.accent,
                  foregroundColor: palette.onAccentColor,
                  padding: const EdgeInsets.symmetric(
                      horizontal: TarteelTokens.spaceLg),
                  minimumSize: const Size(0, 36),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                  ),
                ),
                child: Text(
                  actionLabel!,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.onAccentColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

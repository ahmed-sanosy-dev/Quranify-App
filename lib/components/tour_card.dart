import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// كارت الجولة الواحد على أول تشغيل.
///
/// ١٦ ديسمبر ٢٠٢٦ — القرار بعد ما الجهاز ورّى إن الجولة القديمة (تلات أهداف
/// من `tutorial_coach_mark`) بتترسم كشاشة واحدة فيها تلات جمل مع بعض:
/// **كارت واحد** بعنوان، وتلات صفوف، وزرار «فهمت» واحد. مفيش «التالي»،
/// مفيش مؤشر خطوات، مفيش سهم، ومفيش «تخطي» تاني — «فهمت» هي الخروج.
///
/// التعتيم بيغطي الشاشة كلها **بما فيها شريط التنقل** (قرار المصمم)، والشريط
/// بيفضل قابل للضغط: الضغط عليه بيخرج من الجولة زي الضغط على التعتيم.
///
/// الكارت نفسه مش في النص بالظبط: حافّته السفلية بتقعد فوق الشريط، عشان
/// «فهمت» ما يقعش تحت الشريط على شاشة قصيرة.
class TourCard extends StatelessWidget {
  const TourCard({super.key, required this.onDone});

  /// بيتنادى مرة واحدة: «فهمت» أو ضغطة على التعتيم أو على شريط التنقل.
  final VoidCallback onDone;

  /// مسافة الكارت من تحت: ارتفاع الشريط + المسافة اللي تحتيه + فاصل.
  static const double bottomInset = TarteelTokens.navBarHeight +
      TarteelTokens.navBottomGap +
      TarteelTokens.spaceMd;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final l10n = AppLocalizations.of(context);

    final rows = <(IconData, String, String)>[
      (Icons.touch_app_outlined, l10n.tourRow1Title, l10n.tourRow1Sub),
      // التلات أيقونات كلهم بيعيدوا **الفعل** (دوس · اسحب · اضغط مطول)،
      // مش خليط من حاجة/اتجاه/نتيجة. الأيقونة اللي بتعاكس كلمتها أسوأ من
      // مفيش أيقونة (مراجعة ١٦ ديسمبر ٢٠٢٦).
      (Icons.swipe_right_alt, l10n.tourRow2Title, l10n.tourRow2Sub),
      (Icons.pan_tool_outlined, l10n.tourRow3Title, l10n.tourRow3Sub),
    ];

    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      label: l10n.tourCardTitle,
      // الكارت بيتعرض فوق الـScaffold (في Stack الصفحة)، فمفيش `Material`
      // فوقه. فلاتر بترسم النص اللي مالوش Material بأسلوب التصحيح: تسطير
      // أصفر مزدوج تحت كل سطر (مقاس بالبكسل ١٦ ديسمبر: ٧٦٧٨ بكسل أصفر، كلهم
      // جوّه الكارت، وصفر لما الكارت يتقفل). `Material` شفاف بيحل السبب،
      // مش بيخبّي العرض.
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // التعتيم: بيغطي الشريط كمان، والضغط عليه بيخرج من الجولة.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDone,
                child: ColoredBox(
                  color: palette.background.withValues(alpha: 0.82),
                ),
              ),
            ),
            Positioned(
              left: TarteelTokens.spaceSm,
              right: TarteelTokens.spaceSm,
              bottom: bottomInset,
              child: _Card(rows: rows, onDone: onDone),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.rows, required this.onDone});

  final List<(IconData, String, String)> rows;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final l10n = AppLocalizations.of(context);

    return Container(
      key: const ValueKey<String>('tourCard'),
      padding: const EdgeInsets.all(TarteelTokens.spaceLg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(TarteelTokens.navRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: TarteelTokens.shadowOpacity),
            blurRadius: TarteelTokens.shadowBlur,
            offset: TarteelTokens.shadowOffset,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.tourCardTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            l10n.tourCardSubtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              color: palette.secondaryText,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceMd),
          for (final row in rows) ...[
            _Row(icon: row.$1, title: row.$2, sub: row.$3),
            const SizedBox(height: TarteelTokens.spaceSm),
          ],
          const SizedBox(height: TarteelTokens.spaceXs),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: onDone,
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.onAccentColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                ),
              ),
              child: Text(
                l10n.tourCardDone,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.onAccentColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// صف واحد: أيقونة + عنوان + سطر تحت. الأيقونة الأول، فبتقع على اليمين في RTL.
class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.sub});

  final IconData icon;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // `Directionality` بيقفل انعكاس الأيقونة: سهم اليمين بيفضل يمين.
        Directionality(
          textDirection: TextDirection.ltr,
          child: Icon(icon, size: 22, color: palette.accent),
        ),
        const SizedBox(width: TarteelTokens.spaceSm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  color: palette.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

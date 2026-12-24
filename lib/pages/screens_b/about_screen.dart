import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:quran_fi/consts/app_fonts.dart';
import 'package:quran_fi/consts/quran_text_source.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/pages/screens_b/licenses_screen.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// صف واحد في «عن التطبيق»: اسم + قيمة + سهم.
class SbAboutRow {
  const SbAboutRow({required this.title, this.value, this.url});

  final String title;
  final String? value;

  /// رابط خارجي — **اللافتة في `value` نص مفهوم، والرابط هنا**. ممنوع
  /// نعرض URL خام في سطر.
  final String? url;
}

/// محتوى الشاشة: الإصدار + الصفوف.
///
/// الإصدار **مش مكتوب في الكود**: مصدره الوحيد `pubspec.yaml`، والباني
/// بيمرّره. لو مش ممرّر السطر بيختفي بدل ما يظهر رقم قديم.
class SbAboutContent {
  const SbAboutContent({this.version, this.rows = const <SbAboutRow>[]});

  final String? version;
  final List<SbAboutRow> rows;
}

/// عن التطبيق — تصميم `about_*` (٦ فريمات).
///
/// الشكل من الفريم: هيرو موسّط (علامة ٧٦dp، اسم التطبيق، الإصدار، وصف في
/// سطرين كحد أقصى)، وتحته حاوية صفوف (نصف قطر ١٦) فيها التراخيص والخطوط
/// وسياسة الخصوصية وتواصل معنا.
///
/// **ما هو متعمول وما هو لأ:** الشاشة بتعرض الصفوف وبتنادي الإجراء بتاع كل
/// صف. صفحات التراخيص والسياسة نفسها **مش شغل الشاشة دي** — الباني بيربط
/// الوجهات.
class AboutScreenB extends StatefulWidget {
  const AboutScreenB({
    super.key,
    this.version,
    this.load,
    this.onOpenLicenses,
    this.onOpenFonts,
    this.onOpenPrivacy,
    this.onOpenContact,
    this.onBack,
  });

  /// مصدر المحتوى. الافتراضي: الصفوف الأربعة + الإصدار الممرَّر.
  final Future<SbAboutContent> Function()? load;

  final VoidCallback? onOpenLicenses;
  final VoidCallback? onOpenFonts;
  final VoidCallback? onOpenPrivacy;
  final VoidCallback? onOpenContact;
  final VoidCallback? onBack;

  /// الإصدار اللي بيتعرض. مصدره الوحيد `pubspec.yaml`، والباني بيمرّره
  /// (مفيش نسخة مكتوبة في الكود، وإلا بقت قديمة في أول تحديث).
  final String? version;

  @override
  State<AboutScreenB> createState() => AboutScreenBState();
}

class AboutScreenBState extends State<AboutScreenB>
    with SbLoadMixin<AboutScreenB, SbAboutContent> {
  /// الصفوف الافتراضية — **مصدرها الوحيد هنا**. الـgolden بيقراها بدل ما
  /// يبني نسخة تانية، وإلا بينجح على سطر مش موجود في التطبيق.
  static List<SbAboutRow> defaultRows() => <SbAboutRow>[
        SbAboutRow(
          title: SbStrings.aboutLicenses,
          // **مش نص مكتوب بالإيد:** بيتحسب من نفس قايمة الصفحة.
          value: LicensesScreenB.summary,
        ),
        SbAboutRow(
          title: SbStrings.aboutFonts,
          // من المصدر الوحيد، مش نص مكتوب بالإيد.
          value: appFontsLabel,
        ),
        // روابط الدعم — كانت في `about_page` واتشالت مع التصميم الجديد.
        SbAboutRow(
          title: SbStrings.aboutSupport,
          value: SbStrings.aboutSupportDevValue,
          url: kSupportDevUrl,
        ),
        SbAboutRow(
          title: SbStrings.aboutSupportPersonal,
          value: SbStrings.aboutSupportPersonalValue,
          url: kSupportPersonalUrl,
        ),
        SbAboutRow(
          title: SbStrings.aboutArchive,
          value: SbStrings.aboutArchiveValue,
          url: tilawaVideoSourceUrl,
        ),
        // الصفّين دول لسه من غير وجهة: مفيش نص سياسة خصوصية ولا عنوان
        // تواصل متقرر. سايبينهم ظاهرين لحد قرار الأب — مش زرار ميت لأن
        // `SbRow` بيرسمهم غير مفعّلين لما مفيش `onTap`.
        SbAboutRow(title: SbStrings.aboutPrivacy),
        SbAboutRow(title: SbStrings.aboutContact),
      ];

  @override
  Future<SbAboutContent> loadData() async {
    if (widget.load != null) return widget.load!();
    return SbAboutContent(
      version: widget.version,
      rows: AboutScreenBState.defaultRows(),
    );
  }

  @override
  bool isEmptyData(SbAboutContent value) => value.rows.isEmpty;

  /// بيفتح رابط خارجي، ولو فشل بيقول للمستخدم.
  Future<void> _openUrl(BuildContext context, String url) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      final bool opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        messenger.showSnackBar(SnackBar(content: Text(SbStrings.aboutLinkFailed)));
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(SbStrings.aboutLinkFailed)));
    }
  }

  VoidCallback? _actionFor(SbAboutRow row) {
    if (row.title == SbStrings.aboutLicenses) {
      // الفريم فيه صف «التراخيص» — والصف بيفتح صفحة فيها النصوص فعلًا.
      return widget.onOpenLicenses ??
          () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const LicensesScreenB(),
                ),
              );
    }
    // بنستخدم الكولباك الممرَّر بس لو موجود. قبل كده كان بيرجّع null لو
    // الشاشة اتفتحت من الإعدادات (مفيش كولباكات)، فالصف بيفضل موجود وميت
    // حتى لو ليه رابط.
    if (row.title == SbStrings.aboutFonts && widget.onOpenFonts != null) {
      return widget.onOpenFonts;
    }
    if (row.title == SbStrings.aboutPrivacy && widget.onOpenPrivacy != null) {
      return widget.onOpenPrivacy;
    }
    if (row.title == SbStrings.aboutContact && widget.onOpenContact != null) {
      return widget.onOpenContact;
    }
    final String? url = row.url;
    if (url != null) return () => _openUrl(context, url);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final SbAboutContent content =
        sbValue ?? const SbAboutContent(rows: <SbAboutRow>[]);
    return SbScreen(
      title: SbStrings.aboutTitle,
      subtitle: switch (sbPhase) {
        SbPhase.loading => SbStrings.aboutLoadingSubtitle,
        SbPhase.error => SbStrings.aboutErrorSubtitle,
        _ => null,
      },
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceMd,
          0,
          TarteelTokens.spaceMd,
          TarteelTokens.spaceXl,
        ),
        children: <Widget>[
          _AboutHero(version: content.version),
          if (sbPhase == SbPhase.loading) ...<Widget>[
            const SizedBox(height: TarteelTokens.spaceMd),
            const SbLoadingView(rows: 3),
          ] else if (sbPhase == SbPhase.error) ...<Widget>[
            const SizedBox(height: TarteelTokens.spaceMd),
            SbErrorView(
              title: SbStrings.aboutErrorTitle,
              hint: SbStrings.aboutErrorHint,
              onRetry: () => setState(reload),
            ),
          ] else if (sbPhase == SbPhase.empty) ...<Widget>[
            const SizedBox(height: TarteelTokens.spaceMd),
            SbEmptyView(
              icon: Icons.description_outlined,
              title: SbStrings.aboutEmptyTitle,
              hint: SbStrings.aboutEmptyHint,
              action: SbPrimaryButton(
                label: SbStrings.aboutEmptyAction,
                icon: Icons.refresh,
                onPressed: () => setState(reload),
              ),
            ),
          ] else ...<Widget>[
            const SizedBox(height: TarteelTokens.spaceMd),
            SbGroup(
              children: <Widget>[
                for (final SbAboutRow row in content.rows)
                  SbRow(
                    key: ValueKey<String>('sb-about-${row.title}'),
                    title: row.title,
                    subtitle: row.value,
                    onTap: _actionFor(row),
                    trailing: Icon(
                      Icons.chevron_left,
                      size: 18,
                      color: context.tarteelPalette.secondaryText,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// هيرو الشاشة: علامة ٧٦dp + اسم التطبيق + الإصدار + وصف.
class _AboutHero extends StatelessWidget {
  const _AboutHero({required this.version});

  final String? version;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Column(
        children: <Widget>[
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: palette.accent.withValues(
                alpha: TarteelTokens.accentWashOpacity,
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: palette.accent.withValues(
                  alpha: TarteelTokens.accentWashBorderOpacity,
                ),
              ),
            ),
            child: Icon(Icons.menu_book, size: 32, color: palette.accent),
          ),
          const SizedBox(height: 14),
          Text(
            SbStrings.aboutAppName,
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: palette.text,
            ),
          ),
          if (version != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                '${SbStrings.aboutVersionPrefix} $version',
                key: const ValueKey<String>('sb-about-version'),
                style: sbCaption(context),
              ),
            ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              SbStrings.aboutDescription,
              textAlign: TextAlign.center,
              style: sbBody(
                context,
                size: 12,
                color: palette.mutedOn(palette.background),
              ).copyWith(height: 1.8),
            ),
          ),
        ],
      ),
    );
  }
}

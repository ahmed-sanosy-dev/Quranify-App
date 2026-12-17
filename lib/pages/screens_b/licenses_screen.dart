import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// التراخيص والإسناد — النصوص اللي كانت في `about_page` واتشالت في التصميم
/// الجديد.
///
/// **دي مش محتوى اختياري:** تنزيل CC BY 3.0 وOpenDua CC BY 4.0 وUnlicense
/// شروط ترخيص بتلزمنا نعرض الإسناد. الفريم فيه صف «التراخيص»، والصف ده بيفتح
/// الصفحة دي — مش بيفتح على فاضي.
///
/// النصوص منقولة من `lib/pages/about_page.dart` بالحرف (نفس الإسناد اللي
/// كان معروض للمستخدم)، ومعاها زر لتراخيص المكتبات مفتوحة المصدر من Flutter
/// نفسها (`showLicensePage`).
class LicensesScreenB extends StatelessWidget {
  const LicensesScreenB({super.key, this.onBack, this.onOpenLibraryLicences});

  final VoidCallback? onBack;

  /// زر تراخيص المكتبات — في الاختبار بنمرّره، وفي التطبيق بيفتح
  /// `showLicensePage`.
  final VoidCallback? onOpenLibraryLicences;

  static const List<SbLicenceEntry> entries = <SbLicenceEntry>[
    SbLicenceEntry(
      title: 'نص القرآن',
      source: 'مشروع تنزيل — tanzil.net',
      licence: 'CC BY 3.0',
      short: 'CC BY',
      note: 'النص مخزّن مع التطبيق كما هو بلا تعديل، وحدود الصفحات من '
          'quran-data.xml بنفس الترخيص.',
    ),
    SbLicenceEntry(
      title: 'الأذكار والأدعية',
      source: 'OpenDua',
      licence: 'CC BY 4.0',
      short: 'CC BY',
      note: 'نص الإسناد الرسمي بالإنجليزي محفوظ كما تنشره المكتبة.',
    ),
    SbLicenceEntry(
      title: 'الأحاديث',
      source: 'fawazahmed0/hadith-api',
      licence: 'Unlicense (ملك عام)',
      short: 'Unlicense',
      note: 'الملف مخزّن مع التطبيق، والقسم يعمل بدون إنترنت.',
    ),
    SbLicenceEntry(
      title: 'التفسير',
      source: 'spa5k/tafsir_api',
      licence: 'MIT',
      short: 'MIT',
      note: 'التفسير الميسر، ويُعرض كما هو.',
    ),
    SbLicenceEntry(
      title: 'ترجمة المعاني',
      source: 'QuranEnc.com',
      licence: 'بإذن الناشر',
      short: 'بإذن الناشر',
      note: 'النص يُعرض كما أصدره الناشر بلا تعديل، ويتنزّل عند الطلب.',
    ),
    SbLicenceEntry(
      title: 'التلاوات المرئية',
      source: 'أرشيف الإنترنت — archive.org',
      licence: 'Public Domain Mark 1.0',
      short: 'Public Domain Mark',
      note: 'تُبثّ وقت التشغيل ولا تُخزَّن مع التطبيق.',
    ),
    SbLicenceEntry(
      title: 'الخطوط',
      source: 'Amiri · IBM Plex Sans Arabic · Reem Kufi',
      licence: 'SIL Open Font License 1.1',
      short: 'SIL OFL',
      note: 'نسخة الترخيص محفوظة مع كل خط في assets/fonts.',
    ),
    SbLicenceEntry(
      title: 'التطبيق نفسه',
      source: 'Quranify',
      licence: 'MIT',
      short: 'MIT',
      note: 'مطابق لملف LICENSE في المستودع.',
    ),
  ];

  /// ملخّص السطر في «عن التطبيق» — **بيتحسب من القايمة فوق**، مش مكتوب
  /// بالإيد. كان «OFL · Apache · ISC»: Apache وISC مش موجودين في التطبيق
  /// أصلًا، وCC BY وUnlicense كانوا ناقصين من السطر.
  static String get summary {
    final List<String> names = <String>[];
    for (final SbLicenceEntry e in entries) {
      if (!names.contains(e.short)) names.add(e.short);
    }
    return '${arabicDigits(entries.length)} مصادر · ${names.take(3).join(' · ')}';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return SbScreen(
      title: SbStrings.aboutLicencesTitle,
      subtitle: SbStrings.aboutLicencesSubtitle,
      onBack: onBack ?? () => Navigator.of(context).maybePop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceMd,
          TarteelTokens.spaceSm,
          TarteelTokens.spaceMd,
          TarteelTokens.spaceXl,
        ),
        children: <Widget>[
          for (final SbLicenceEntry entry in entries)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(kSbCardRadius),
                border: Border.all(color: palette.lineColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(entry.title, style: sbSectionLabel(context)),
                  const SizedBox(height: 4),
                  Text(
                    '${entry.source} · ${entry.licence}',
                    style: sbBody(context, size: 13).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(entry.note, style: sbCaption(context)),
                ],
              ),
            ),
          const SizedBox(height: TarteelTokens.spaceSm),
          SbPrimaryButton(
            label: SbStrings.aboutLibLicences,
            icon: Icons.description_outlined,
            onPressed: onOpenLibraryLicences ??
                () => showLicensePage(
                      context: context,
                      applicationName: SbStrings.aboutAppName,
                      applicationLegalese: SbStrings.aboutLegalese,
                    ),
          ),
        ],
      ),
    );
  }
}

/// سطر ترخيص: العنوان · المصدر · الترخيص · ملاحظة.
class SbLicenceEntry {
  const SbLicenceEntry({
    required this.title,
    required this.source,
    required this.licence,
    required this.short,
    required this.note,
  });

  final String title;
  final String source;
  final String licence;

  /// اسم الترخيص من غير نسخته («CC BY» مش «CC BY 3.0») — للاستخدام في
  /// سطر ملخّص، لأن نسخة الترخيص رقم لاتيني.
  final String short;

  final String note;
}

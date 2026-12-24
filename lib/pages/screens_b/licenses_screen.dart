import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:quran_fi/consts/adhan_credits.dart';
import 'package:quran_fi/consts/quran_text_source.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/helper/bidi.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// التراخيص والإسناد — النصوص اللي كانت في `about_page` واتشالت في التصميم
/// الجديد.
///
/// **دي مش محتوى اختياري:** تنزيل CC BY 3.0 وOpenDua CC BY 4.0 وUnlicense
/// شروط ترخيص بتلزمنا نعرض الإسناد. الفريم فيه صف «التراخيص»، والصف ده بيفتح
/// الصفحة دي — مش بيفتح على فاضي.
///
/// الصفحة على طبقتين:
///   ١) كروت ملخّصة (مصدر + ترخيص + ملاحظة) — دي الشكل من الفريم.
///   ٢) **نص الإسناد الكامل** تحتهم، منقول من `lib/pages/about_page.dart`
///      بالحرف (نفس النص اللي كان معروض للمستخدم، بنفس الروابط). الطبقة دي
///      هي اللي بتخلّي مسح `about_page` آمن: مفيش نص ترخيص بيروح معاها.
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
      title: 'الإذاعات',
      source: 'mp3quran.net',
      licence: 'شروط الموقع',
      short: 'mp3quran',
      note: 'بثّ مباشر من مكتبة mp3quran.net، وشروط الموقع معروضة في '
          'الإسناد تحت.',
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
    final l10n = AppLocalizations.of(context);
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

          // ===== نص الإسناد الكامل =====
          // منقول حرفيًا من `about_page` — الشروط (CC BY 3.0 / CC BY 4.0)
          // بتلزم بعرض النص نفسه، مش باسم المصدر بس.
          const SizedBox(height: TarteelTokens.spaceMd),
          Text(
            'نص الإسناد الكامل',
            style: sbSectionLabel(context),
          ),
          const SizedBox(height: TarteelTokens.spaceSm),

          // --- الخطوط ---
          _AttrHeading('خطوط التطبيق'),
          _AttrBody(isolateLatin(
            'نص القرآن بخط Amiri. واجهة التطبيق بخط IBM Plex Sans Arabic '
            'وأسماء العناوين بخط ReemKufi. الخطوط الثلاثة بترخيص '
            'SIL Open Font License 1.1، ونسخة الترخيص محفوظة مع كل خط في '
            'مجلد assets/fonts داخل المشروع.',
          )),
          _AttrLink(
            label: 'Amiri — SIL Open Font License 1.1',
            url: 'https://github.com/aliftype/amiri',
          ),

          // --- نص القرآن ---
          if (kQuranTextFromTanzil) ...<Widget>[
            _AttrHeading(l10n.aboutQuranSourceTitle),
            _AttrBody(l10n.aboutQuranSourceBody),
            _AttrStrong(kQuranAttributionLine),
            _AttrNotice(kQuranLicenseNotice),
            _AttrLink(label: 'tanzil.net', url: kTanzilUrl),
            _AttrLink(
              label: 'رخصة نص تنزيل (CC BY 3.0)',
              url: kTanzilLicenseUrl,
              icon: Icons.description_outlined,
            ),
          ],

          // --- الأذكار ---
          _AttrHeading('إسناد الأذكار'),
          _AttrBody(isolateLatin(l10n.aboutAzkarBody)),
          // نص الإسناد الرسمي لـOpenDua بالإنجليزي، حرفيًا كما تنشره.
          _VerbatimBlock(
            title: isolateLatin('إسناد OpenDua (CC BY 4.0)'),
            body: kOpenDuaAttributionEnglish,
          ),
          _AttrLink(label: 'opendua.org', url: kOpenDuaUrl),
          _AttrBody(isolateLatin(l10n.aboutAzkarSectionsBody)),
          _AttrCaption(
            '٢٢ قسمًا من أقسام الأذكار (٤٩ ذكرًا) النص العربي لهم غير موجود في '
            'المصدر نفسه، فمش ظاهرين في القائمة. النصوص المنشورة تُعرض كما '
            'وردت بلا تعديل.',
          ),
          _AttrLink(
            label:
                'Duas & Azkar with Translation and Transliteration, SAKINA DevGroup',
            url: kAzkarSourceUrl,
          ),

          // --- التلاوات الصوتية ---
          _AttrHeading('إسناد التلاوات'),
          _AttrBody(l10n.aboutRecitationsBody),
          _AttrLink(label: 'mp3quran.net', url: kMp3QuranUrl),
          _AttrLink(label: 'mp3quran.net/privacy', url: kMp3QuranTermsUrl),

          // --- الأحاديث والإذاعات والتلاوات المرئية ---
          _AttrHeading('إسناد الأحاديث والتلاوات المرئية'),
          _AttrBody(
            'الأحاديث من مشروع fawazahmed0/hadith-api، ترخيصه Unlicense '
            '(ملك عام). النصوص مخزّنة مع التطبيق كما هي بلا تعديل، والقسم '
            'يعمل بدون إنترنت.\n'
            'الإذاعات من مكتبة mp3quran.net وتعمل بثًّا مباشرًا.\n'
            'التلاوات المرئية من أرشيف الإنترنت (archive.org)، ترخيص '
            'Public Domain Mark 1.0، وتُبثّ وقت التشغيل ولا تُخزَّن مع التطبيق.',
          ),
          _AttrLink(
            label: 'fawazahmed0/hadith-api (Unlicense)',
            url: 'https://github.com/fawazahmed0/hadith-api',
            icon: Icons.description_outlined,
          ),
          _AttrLink(
            label: 'أرشيف التلاوات المرئية (Public Domain Mark 1.0)',
            url: 'https://archive.org/details/QariAbdulKabirHadidi_Suwar_Video',
            icon: Icons.ondemand_video_outlined,
          ),

          // --- الترجمة: الناشر والنسخة من meta.json، مش مكتوبين بالإيد ---
          _AttrHeading('مصدر الترجمة'),
          FutureBuilder<TranslationMeta>(
            future: _translationMeta(),
            builder: (context, snapshot) {
              final meta = snapshot.data;
              if (meta == null) return const SizedBox.shrink();
              // ٢١ ديسمبر ٢٠٢٦: الاختيار بقى ممكن يكون عربي (المختصر في
              // التفسير). الإسناد بيتبني من بيانات الاختيار نفسه، مش من نص
              // إنجليزي ثابت — النسبة للمؤلف مش اختيارية.
              final arabic = meta.language == 'ar';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _AttrBody(
                    arabic
                        ? '${meta.title} — ${meta.publisher}، '
                            'النسخة ${meta.version}، عبر Quranic Universal '
                            'Library (QUL) — qul.tarteel.ai. النص يُعرض كما '
                            'أصدره المركز بلا تعديل، وبيتنزّل عند الطلب '
                            'ويتخزّن على الجهاز.'
                        : 'ترجمة معاني القرآن الكريم إلى الإنجليزية — '
                            '${meta.publisher}، النسخة ${meta.version}، '
                            'عبر QuranEnc.com. النص يُعرض كما أصدره الناشر '
                            'بلا تعديل، والحواشي في موضعها من الآية.',
                  ),
                  _AttrLink(
                    label: arabic ? 'qul.tarteel.ai' : 'quranenc.com',
                    url: meta.source,
                  ),
                ],
              );
            },
          ),

          // --- التفسير ---
          _AttrHeading('مصدر التفسير'),
          _AttrBody(
            'التفسير الميسر من مشروع spa5k/tafsir_api، ورخصة المستودع MIT. '
            'النص يُعرض كما هو بلا تعديل، ويتنزّل عند الطلب ويُحفظ على الجهاز.',
          ),
          _AttrLink(
            label: 'spa5k/tafsir_api (MIT)',
            url: 'https://github.com/spa5k/tafsir_api',
            icon: Icons.description_outlined,
          ),

          // --- أصوات الأذان ---
          _AttrHeading('مصادر الأصوات'),
          _AttrBody(
            'أصوات الأذان في التطبيق تسجيلات حقيقية بترخيص مفتوح. الإسناد '
            'تحت مكتوب زي ما بتطلب الرخصة.',
          ),
          for (final credit in kAdhanCredits) ...<Widget>[
            const SizedBox(height: TarteelTokens.spaceSm),
            _VerbatimBlock(title: credit.title, body: credit.body),
            _AttrLink(label: credit.linkLabel, url: credit.url),
          ],

          // --- رخصة التطبيق نفسه ---
          const SizedBox(height: TarteelTokens.spaceSm),
          _VerbatimBlock(
            title: l10n.aboutLicenseTitle,
            body: l10n.aboutLicenseBody,
          ),

          const SizedBox(height: TarteelTokens.spaceLg),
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

/// بيانات الترجمة المضمّنة (الناشر والنسخة) — من الأصل، مش من نص مكتوب.
Future<TranslationMeta> _translationMeta() =>
    selectedTranslationKey().then(translationChoiceMeta);

/// عنوان قسم داخل نص الإسناد.
class _AttrHeading extends StatelessWidget {
  const _AttrHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: TarteelTokens.spaceMd, bottom: 6),
        child: Text(
          text,
          style: sbBody(context, size: 15).copyWith(fontWeight: FontWeight.w700),
        ),
      );
}

/// فقرة نص عادي — عربي، اتجاه RTL.
class _AttrBody extends StatelessWidget {
  const _AttrBody(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: sbBody(context, size: 13),
        ),
      );
}

/// سطر إسناد بخط بارز — الصيغة الصريحة للنسبة.
class _AttrStrong extends StatelessWidget {
  const _AttrStrong(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: sbBody(context, size: 13).copyWith(fontWeight: FontWeight.w700),
        ),
      );
}

/// إشعار رخصة — أفتح من النص الأساسي.
class _AttrNotice extends StatelessWidget {
  const _AttrNotice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: sbCaption(context),
        ),
      );
}

/// حاشية صغيرة — توضيح مش شرط ترخيص.
class _AttrCaption extends StatelessWidget {
  const _AttrCaption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          text,
          textDirection: TextDirection.rtl,
          style: sbCaption(context),
        ),
      );
}

/// صف رابط خارجي: اسم واضح قابل للضغط بدل إظهار الرابط الخام.
class _AttrLink extends StatelessWidget {
  const _AttrLink({
    required this.label,
    required this.url,
    this.icon = Icons.open_in_new,
  });

  final String label;
  final String url;
  final IconData icon;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = SbStrings.aboutLinkFailed;
    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: palette.accent),
            const SizedBox(width: TarteelTokens.spaceSm),
            Expanded(
              child: Text(
                label,
                style: sbBody(context, size: 13, color: palette.accent)
                    .copyWith(
                  decoration: TextDecoration.underline,
                  decorationColor: palette.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بلوك مطوي: العنوان ظاهر والنص الطويل (رخصة MIT، إسناد OpenDua بالإنجليزي)
/// مخفي لحد ما المستخدم يفتحه، عشان ما ياخدش مساحة الشاشة من المحتوى.
class _VerbatimBlock extends StatefulWidget {
  const _VerbatimBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  State<_VerbatimBlock> createState() => _VerbatimBlockState();
}

class _VerbatimBlockState extends State<_VerbatimBlock> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        border: Border.all(color: palette.lineColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(TarteelTokens.spaceMd),
              child: Row(
                children: <Widget>[
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: palette.accent,
                  ),
                  const SizedBox(width: TarteelTokens.spaceSm),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: sbBody(context, size: 13).copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_open)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceMd,
                0,
                TarteelTokens.spaceMd,
                TarteelTokens.spaceMd,
              ),
              // النص إنجليزي: يُعرض باتجاه LTR داخل صفحة RTL
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  widget.body,
                  textAlign: TextAlign.left,
                  style: sbCaption(context).copyWith(height: 1.6),
                ),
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

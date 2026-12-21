import 'package:flutter/material.dart';
import 'package:quran_fi/consts/adhan_credits.dart';
import 'package:quran_fi/consts/quran_text_source.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/helper/bidi.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:url_launcher/url_launcher.dart';

/// شاشة «عن التطبيق»: تعريف مختصر وإشعار رخصة MIT مطابق لملف LICENSE.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutApp)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(TarteelTokens.spaceLg),
          children: [
            Text(
              l10n.aboutIntro,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 16,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              'خطوط التطبيق',
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              isolateLatin(
                'نص القرآن بخط Amiri. واجهة التطبيق بخط IBM Plex Sans Arabic '
                'وأسماء العناوين بخط ReemKufi. الخطوط الثلاثة بترخيص '
                'SIL Open Font License 1.1، ونسخة الترخيص محفوظة مع كل خط في '
                'مجلد assets/fonts داخل المشروع.',
              ),
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            _AboutLinkTile(
              label: 'Amiri — OFL 1.1',
              url: 'https://github.com/aliftype/amiri',
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              l10n.aboutAzkarTitle,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              isolateLatin(l10n.aboutAzkarBody),
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            // نص الإسناد الرسمي لـOpenDua بالإنجليزي، حرفيًا كما تنشره، في
            // بلوك مطوي زي رخصة MIT.
            _LicenseBlock(
              title: isolateLatin('إسناد OpenDua (CC BY 4.0)'),
              body: kOpenDuaAttributionEnglish,
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            _AboutLinkTile(label: 'opendua.org', url: kOpenDuaUrl),
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              l10n.aboutAzkarSectionsTitle,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              isolateLatin(l10n.aboutAzkarSectionsBody),
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              '٢٢ قسمًا من أقسام الأذكار (٤٩ ذكرًا) النص العربي لهم غير موجود في '
              'المصدر نفسه، فمش ظاهرين في القائمة. النصوص المنشورة تُعرض كما '
              'وردت بلا تعديل.',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                height: 1.7,
                color: colorScheme.outline,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            _AboutLinkTile(
              label:
                  'Duas & Azkar with Translation and Transliteration, SAKINA DevGroup',
              url: kAzkarSourceUrl,
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              l10n.aboutRecitationsTitle,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              l10n.aboutRecitationsBody,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            _AboutLinkTile(label: 'mp3quran.net', url: kMp3QuranUrl),
            _AboutLinkTile(
              label: 'mp3quran.net/privacy',
              url: kMp3QuranTermsUrl,
            ),
            if (kQuranTextFromTanzil) ...[
              const SizedBox(height: TarteelTokens.spaceLg),
              Text(
                l10n.aboutQuranSourceTitle,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: TarteelTokens.spaceSm),
              Text(
                l10n.aboutQuranSourceBody,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  height: 1.7,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: TarteelTokens.spaceXs),
              // سطر الإسناد بصيغته الصريحة، ثم إشعار الرخصة ولينكها الرسمي.
              Text(
                kQuranAttributionLine,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: TarteelTokens.spaceXs),
              Text(
                kQuranLicenseNotice,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 13,
                  height: 1.6,
                  color: colorScheme.inversePrimary,
                ),
              ),
              _AboutLinkTile(label: 'tanzil.net', url: kTanzilUrl),
              _AboutLinkTile(
                label: 'رخصة نص تنزيل (CC BY 3.0)',
                url: kTanzilLicenseUrl,
                icon: Icons.description_outlined,
              ),
            ],
            // إسناد الترجمة: الناشر والمصدر والنسخة. النسخة بتتقري من
            // `meta.json` اللي السكربت بيولّده وقت البناء — مش مكتوبة هنا،
            // وإلا الإسناد هيقول رقم قديم بعد أول تحديث.
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              'الترجمة',
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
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
                  children: [
                    Text(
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
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 14,
                        height: 1.7,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: TarteelTokens.spaceXs),
                    _AboutLinkTile(
                      label: arabic ? 'qul.tarteel.ai' : 'quranenc.com',
                      url: meta.source,
                    ),
                  ],
                );
              },
            ),
            // إسناد التفسير (مصحف بالتفسير): المصدر والرخصة كما يعلنها GitHub.
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              'التفسير',
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              'التفسير الميسر من مشروع spa5k/tafsir_api، ورخصة المستودع MIT. '
              'النص يُعرض كما هو بلا تعديل، ويتنزّل عند الطلب ويُحفظ على الجهاز.',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            _AboutLinkTile(
              label: 'spa5k/tafsir_api (MIT)',
              url: 'https://github.com/spa5k/tafsir_api',
              icon: Icons.description_outlined,
            ),
            // إسناد الأحاديث والإذاعات والتلاوات المرئية (١.٠.٩).
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              'الأحاديث والإذاعات والتلاوات',
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              'الأحاديث من مشروع fawazahmed0/hadith-api، ترخيصه Unlicense '
              '(ملك عام). النصوص مخزّنة مع التطبيق كما هي بلا تعديل، والقسم '
              'يعمل بدون إنترنت.\n'
              'الإذاعات من مكتبة mp3quran.net وتعمل بثًّا مباشرًا.\n'
              'التلاوات المرئية من أرشيف الإنترنت (archive.org)، ترخيص '
              'Public Domain Mark 1.0، وتُبثّ وقت التشغيل ولا تُخزَّن مع التطبيق.',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            _AboutLinkTile(
              label: 'fawazahmed0/hadith-api (Unlicense)',
              url: 'https://github.com/fawazahmed0/hadith-api',
              icon: Icons.description_outlined,
            ),
            _AboutLinkTile(
              label: 'أرشيف التلاوات المرئية (Public Domain Mark 1.0)',
              url:
                  'https://archive.org/details/QariAbdulKabirHadidi_Suwar_Video',
              icon: Icons.ondemand_video_outlined,
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              l10n.aboutSupportTitle,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            _AboutLinkTile(
              label: l10n.aboutSupportDev,
              url: kSupportDevUrl,
              icon: Icons.camera_alt_outlined,
            ),
            _AboutLinkTile(
              label: l10n.aboutSupportPersonal,
              url: kSupportPersonalUrl,
              icon: Icons.camera_alt_outlined,
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            // نص رخصة MIT طويل وإنجليزي: بلوك مطوي مقفول افتراضيًا عشان
            // مصدر النص يبقى فوق وما ياخدش نص الشاشة.
            _LicenseBlock(
              title: l10n.aboutLicenseTitle,
              body: l10n.aboutLicenseBody,
            ),
            const SizedBox(height: TarteelTokens.spaceLg),
            Text(
              'مصادر الأصوات',
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Text(
              'أصوات الأذان في التطبيق تسجيلات حقيقية بترخيص مفتوح. الإسناد '
              'تحت مكتوب زي ما بتطلب الرخصة.',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 14,
                height: 1.7,
                color: colorScheme.onSurface,
              ),
            ),
            for (final credit in kAdhanCredits) ...[
              const SizedBox(height: TarteelTokens.spaceSm),
              _LicenseBlock(title: credit.title, body: credit.body),
              _AboutLinkTile(label: credit.linkLabel, url: credit.url),
            ],
            const SizedBox(height: TarteelTokens.spaceLg),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.aboutClose),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// صف رابط خارجي: اسم واضح قابل للضغط بدل إظهار الرابط الخام.
class _AboutLinkTile extends StatelessWidget {
  const _AboutLinkTile({
    required this.label,
    required this.url,
    this.icon = Icons.open_in_new,
  });

  final String label;
  final String url;
  final IconData icon;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = AppLocalizations.of(context).aboutLinkFailed;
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
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: TarteelTokens.spaceSm,
          horizontal: TarteelTokens.spaceXs,
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: colorScheme.primary),
            const SizedBox(width: TarteelTokens.spaceSm),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  height: 1.6,
                  color: colorScheme.primary,
                  decoration: TextDecoration.underline,
                  decorationColor: colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// بلوك مطوي: العنوان ظاهر والنص الإنجليزي الطويل (رخصة MIT) مخفي لحد ما
/// المستخدم يفتحه، عشان ما ياخدش مساحة الشاشة من محتوى التطبيق.
class _LicenseBlock extends StatefulWidget {
  const _LicenseBlock({required this.title, required this.body});

  final String title;
  final String body;

  @override
  State<_LicenseBlock> createState() => _LicenseBlockState();
}

class _LicenseBlockState extends State<_LicenseBlock> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.secondary,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.all(TarteelTokens.spaceMd),
              child: Row(
                children: [
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                    color: colorScheme.inversePrimary,
                  ),
                  const SizedBox(width: TarteelTokens.spaceSm),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.inversePrimary,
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
              // نص الرخصة إنجليزي: يُعرض باتجاه LTR داخل صفحة RTL
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  widget.body,
                  textAlign: TextAlign.left,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    height: 1.6,
                    color: colorScheme.inversePrimary,
                  ),
                ),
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

/// أرقام النسخة بأرقام عربية-هندية زي باقي التطبيق («١٫١٫٢»).
String arabicDigitsText(String value) {
  const western = <String>['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const eastern = <String>['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  var out = value;
  for (var i = 0; i < western.length; i++) {
    out = out.replaceAll(western[i], eastern[i]);
  }
  return out;
}

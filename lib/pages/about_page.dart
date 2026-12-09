import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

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
              l10n.aboutLicenseTitle,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: TarteelTokens.spaceSm),
            Container(
              padding: const EdgeInsets.all(TarteelTokens.spaceMd),
              decoration: BoxDecoration(
                color: colorScheme.secondary,
                borderRadius:
                    BorderRadius.circular(TarteelTokens.radiusMd),
              ),
              // نص الرخصة إنجليزي: يُعرض باتجاه LTR داخل صفحة RTL
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  l10n.aboutLicenseBody,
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

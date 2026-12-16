import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';

void addSurahToPlaylist(BuildContext context, Surah surah) async {
  final pageManager = getIt<PageManager>();
  final l10n = AppLocalizations.of(context);

  bool alreadyInPlaylist = await pageManager.add(surah);

  final String text = alreadyInPlaylist
      ? l10n.surahAlreadyInPlaylist
      : l10n.addedToPlaylist(arabicDigits(1));

  if (context.mounted) showSnackBar(context, text);
}

void showSnackBar(BuildContext context, String text) {
  final snackBar = SnackBar(
    content: Text(text),
    elevation: 10,
    margin: const EdgeInsets.all(5),
    behavior: SnackBarBehavior.floating,
  );

  ScaffoldMessenger.of(context).showSnackBar(snackBar);
}

/// FR-15: موافقة صريحة قبل أول تشغيل لصوت طبيعة، والقرار يُحفظ.
Future<bool> confirmNatureSound(BuildContext context) async {
  if (await SharedPrefs.getSoundConsent()) return true;
  if (!context.mounted) return false;

  final l10n = AppLocalizations.of(context);
  final bool? agreed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.natureSoundConsentTitle),
      content: Text(l10n.natureSoundConsentBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.natureSoundConsentDeny),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.natureSoundConsentAllow),
        ),
      ],
    ),
  );

  if (agreed == true) await SharedPrefs.setSoundConsent(true);
  return agreed == true;
}

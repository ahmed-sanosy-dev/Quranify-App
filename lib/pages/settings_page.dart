import 'package:feedback/feedback.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:share_plus/share_plus.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Recitator defaultRecitator;
  final pageManager = getIt<PageManager>();
  late final List<Recitator> recitations;
  int defaultRecitatorId = 7;

  @override
  void initState() {
    super.initState();
    recitations = pageManager.recitators;
    _loadPrefs();
  }

  void _shareHandler(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ShareResult result = await SharePlus.instance
        .share(ShareParams(text: l10n.shareMessage));
    if (result.status == ShareResultStatus.success && context.mounted) {
      showSnackBar(context, l10n.thanksForSharing);
    }
  }

  Future<void> _loadPrefs() async {
    defaultRecitatorId =
        await (SharedPrefs.getDefaultRecitator()) ?? defaultRecitatorId;
    setState(() {
      defaultRecitator =
          recitations.firstWhere((reciter) => reciter.id == defaultRecitatorId);
    });
  }

  void changeReciter(Recitator? newRecitator) async {
    if (newRecitator != null) {
      setState(() {
        defaultRecitator = newRecitator;
        defaultRecitatorId = newRecitator.id;
      });
      SharedPrefs.setDefaultRecitator(newRecitator.id);
      await pageManager.setDefaultRecitator(newRecitator.id);
    }
  }

  void openRecitatorsSetting() {
    showDialog(
        context: context,
        builder: (context) => Dialog(
              child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: recitations.length,
                  itemBuilder: (context, index) {
                    final reciter = recitations[index];

                    return RadioListTile(
                      title: Text(reciter.name),
                      groupValue: defaultRecitator.id,
                      value: reciter.id,
                      onChanged: (int? newId) =>
                          changeReciter(recitations.firstWhere(
                        (recitator) => recitator.id == newId,
                      )),
                    );
                  }),
            ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Column(
      children: [
        // dark and light mode
        settingsTile(context,
            title: l10n.darkMode,
            child:

                // switch
                CupertinoSwitch(
              value: themeProvider.isDarkMode,
              activeTrackColor: Theme.of(context).colorScheme.primary,
              onChanged: (_) => themeProvider.toggleTheme(),
            )),

        // defualt recitator
        InkWell(
            onTap: openRecitatorsSetting,
            child: settingsTile(context,
                title: l10n.defaultReciter,
                child: Text(recitations
                    .firstWhere((reciter) =>
                        reciter.id == (defaultRecitatorId)) // Mishari
                    .name))),

        // Share App Button
        InkWell(
            onTap: () => _shareHandler(context),
            child: settingsTile(context,
                title: l10n.shareApp, child: const Icon(Icons.share))),

        InkWell(
          onTap: () => BetterFeedback.of(context).show(
            (feedback) => submitFeedback(feedback, l10n.feedbackSubject),
          ),
          child: settingsTile(context,
              title: l10n.reportBug,
              child: const Icon(Icons.bug_report_outlined)),
        ),

        // About: licence notice and credits
        InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AboutPage()),
          ),
          child: settingsTile(context,
              title: l10n.aboutApp,
              child: const Icon(Icons.info_outline)),
        ),
      ],
    );
  }
}

Widget settingsTile(BuildContext context,
        {required String title, Widget? child}) =>
    Container(
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(TarteelTokens.radiusMd)),
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      margin: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceLg, vertical: TarteelTokens.spaceXs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // dark mode
          Text(
            title,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),

          if (child != null) child
        ],
      ),
    );

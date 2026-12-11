import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

List<TargetFocus> surahsTargetsPage(
    {required BuildContext context,
    required GlobalKey surahIconKey,
    required GlobalKey searchIconKey,
    required GlobalKey changeViewKey}) {
  final l10n = AppLocalizations.of(context);
  List<TargetFocus> targets = [];

  TargetFocus target({required GlobalKey keyTarget, required Widget child}) =>
      TargetFocus(
          keyTarget: keyTarget,
          alignSkip: Alignment.topLeft,
          radius: 10,
          shape: ShapeLightFocus.Circle,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (context, controller) =>
                  Container(alignment: Alignment.center, child: child),
            )
          ]);

  targets.add(target(
    keyTarget: surahIconKey,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(l10n.tourListen,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(l10n.tourSwipe,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text(l10n.tourHold,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))
      ],
    ),
  ));

  targets.add(target(
      keyTarget: searchIconKey,
      child: Text(
        l10n.tourSearch,
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      )));

  targets.add(target(
      keyTarget: changeViewKey,
      child: Text(l10n.tourLayout,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))));

  // targets.add(target(keyTarget: viewChangeKey, ))

  return targets;
}

/// الأهداف اللي ليها موضع فعلي في الشجرة.
///
/// R1-٣ (١١ ديسمبر ٢٠٢٦): أي هدف مفتاحه مش مرسوم (`currentContext == null`)
/// بيخلي `tutorial_coach_mark` يرمي
/// `FormatException: It was not possible to obtain target position (null)`
/// ويطبعها في الكونسول كل تشغيل. بنمرر المرسوم بس.
List<TargetFocus> attachedTourTargets(List<TargetFocus> targets) => targets
    .where((target) => target.keyTarget?.currentContext != null)
    .toList(growable: false);

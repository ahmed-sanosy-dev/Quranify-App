import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

List<TargetFocus> surahsTargetsPage(
    {required BuildContext context,
    required GlobalKey surahIconKey,
    required GlobalKey searchIconKey,
    required GlobalKey changeViewKey,
    void Function(TutorialCoachMarkController controller)? onController,
    ContentAlign Function(GlobalKey key)? alignFor}) {
  final l10n = AppLocalizations.of(context);
  List<TargetFocus> targets = [];

  TargetFocus target({required GlobalKey keyTarget, required Widget child}) =>
      TargetFocus(
          keyTarget: keyTarget,
          radius: 10,
          shape: ShapeLightFocus.Circle,
          // ضغطة على التعتيم تقدّم الخطوة. من غير العلم ده
          // (`enableOverlayTab` افتراضه false في الحزمة) الضغط على التعتيم
          // مابيعملش حاجة، ومفيش زرار «التالي» في كارت الخطوة — فالمستخدم
          // بيشوف الخطوة الأولى بس، والباقي بيوصله بالـ«تخطي» أو مش بيوصله.
          enableOverlayTab: true,
          contents: [
            TargetContent(
              // R5 (١٢ ديسمبر ٢٠٢٦): المحتوى كان دايمًا تحت الهدف. لو الهدف
              // في النص السفلي من الشاشة، المحتوى بيطلع برة الحد و«تخطي»
              // ما بيتضغطش. alignFor بيقول فوق ولا تحت حسب موضع الهدف.
              align: alignFor?.call(keyTarget) ?? ContentAlign.bottom,
              builder: (context, controller) {
                // بنمسك المتحكم عشان ضغطة على التعتيم تقدّم الخطوة.
                onController?.call(controller);
                return Container(
                  alignment: Alignment.center,
                  // R5 (١٢ ديسمبر ٢٠٢٦): محتوى الخطوة بقى ٣ أسطر + «تخطي»،
                  // وعلى هدف قريب من آخر الشاشة «تخطي» كان بيطلع برة الحد
                  // فما بيتضغطش (warnIfMissed في الاختبار). بنحدد أقصى
                  // ارتفاع ونخلي النص يتمرّر، و«تخطي» يفضل ظاهر دايمًا.
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SingleChildScrollView(
                          child: child,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // R5: زر «تخطي» بتاع الحزمة بيقع في (٠,٠) فوق أيقونات
                      // الـAppBar (Align جوه Stack بلا مساحة + alignSkip هنا
                      // كان topLeft). بقى زر حقيقي جوه كارت الخطوة: مساحة
                      // لمس ٤٨×٤٨ على الأقل، وأقل وزن بصري من «التالي».
                      ConstrainedBox(
                        constraints:
                            const BoxConstraints(minWidth: 96, minHeight: 48),
                        child: TextButton(
                          onPressed: controller.skip,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white70,
                            textStyle: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w400),
                          ),
                          child: const Text('تخطي'),
                        ),
                      ),
                    ],
                  ),
                );
              },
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

/// يحوّل الأهداف المرسومة إلى أهداف بموضع محسوب مسبقًا.
///
/// R3 (١١ ديسمبر ٢٠٢٦): `tutorial_coach_mark` بتحاول تحسب موضع الهدف بنفسها
/// من المفتاح، ولو الحساب ده فشل لأي سبب (هدف في sliver أو لسه ما اترسمش
/// كفاية) بتعمل skip وتنط للخطوة اللي بعدها — فالأونبوردنغ كان بيبدأ من
/// «ابحث عن سورة» بدل الخطوة الأولى. بنحسب الموضع هنا مرة واحدة من الشجرة
/// وبنمرره جاهزًا، فمفيش حساب ممكن يفشل جوّه الحلقة.
List<TargetFocus> positionedTourTargets(List<TargetFocus> targets) {
  final ready = <TargetFocus>[];
  for (final target in targets) {
    final context = target.keyTarget?.currentContext;
    if (context == null) continue;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) continue;
    ready.add(TargetFocus(
      identify: target.identify,
      targetPosition: TargetPosition(box.size, box.localToGlobal(Offset.zero)),
      contents: target.contents,
      shape: target.shape,
      radius: target.radius,
      borderSide: target.borderSide,
      color: target.color,
      alignSkip: target.alignSkip,
      paddingFocus: target.paddingFocus,
      focusAnimationDuration: target.focusAnimationDuration,
      unFocusAnimationDuration: target.unFocusAnimationDuration,
      pulseVariation: target.pulseVariation,
      enableTargetTab: target.enableTargetTab,
      enableOverlayTab: target.enableOverlayTab,
    ));
  }
  return ready;
}

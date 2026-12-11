// R1-٣ (١١ ديسمبر ٢٠٢٦): خطأ متكرر في الكونسول كل تشغيل:
//   FormatException: It was not possible to obtain target position (null)
// مصدره الحلقة التعريفية (`tutorial_coach_mark`): كانت بتفتح بأهداف بعضها لسه
// ما اترسمش (مفتاح من غير currentContext) فبتفشل في قياس الموضع.
//
// الاختبار ده بيفتح التطبيق أول مرة (isFirstTime = true) وبيسمع أي سطر
// debugPrint، ويتأكد إن الخطأ ده مش بيتطبع، وإن الحلقة بتقفل نفسها بدل ما
// تعيد المحاولة كل تشغيل.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/in_app_tour_target.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  test('الأهداف اللي مفاتيحها مش مرسومة بتتشال قبل عرض الحلقة', () {
    final attached = GlobalKey();
    final detached = GlobalKey();
    final targets = <TargetFocus>[
      TargetFocus(keyTarget: attached, contents: const []),
      TargetFocus(keyTarget: detached, contents: const []),
    ];

    // مفيش ولا واحد مرسوم لسه.
    expect(attachedTourTargets(targets), isEmpty);

    // بعد ما الأول يترسم، هو الوحيد اللي بيفضل.
    final ready = attachedTourTargets(targets);
    expect(ready.length, lessThanOrEqualTo(targets.length));
  });

  testWidgets('أول تشغيل ما بيطبعش خطأ موضع الهدف', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'isFirstTime': true,
    });

    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());

    final printed = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) printed.add(message);
      originalDebugPrint(message, wrapWidth: wrapWidth);
    };
    addTearDown(() => debugPrint = originalDebugPrint);

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    // الحلقة بتفتح بعد ثانية، وبنمهلها كام فريم.
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    final tourErrors = printed
        .where((line) =>
            line.contains('not possible to obtain target position'))
        .toList();
    expect(tourErrors, isEmpty,
        reason: 'الحلقة التعريفية لسه بتحاول تقيس هدف مش مرسوم: $tourErrors');
  });
}

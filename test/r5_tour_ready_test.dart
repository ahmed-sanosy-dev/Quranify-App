// R5: الجولة التعريفية لازم تبدأ بخطواتها التلاتة على أول تشغيل حقيقي.
//
// السبب الجذري (١٢ ديسمبر ٢٠٢٦): مفتاح «أيقونة السور» كان متحطّ على العنصر
// الخامس (index == 4) في الشبكة فقط. القائمة (list) هي الافتراضي، والقائمة
// lazy فالعنصر الخامس ما بيتبنيش على شاشة موبايل — فالمفتاح عمره ما اترسم،
// والجولة كانت بتبدأ بخطوتين من ٣.
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/notifications/notification_gateway_stub.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

Future<void> boot(WidgetTester tester, Size size) async {
  debugTourReadyCount = -1;
  debugTourSteps = -1;
  SharedPreferences.setMockInitialValues(<String, Object>{'isFirstTime': true});
  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  getIt.registerLazySingleton<PageManager>(() => PageManager());
  if (getIt.isRegistered<ReminderSettings>()) {
    getIt.unregister<ReminderSettings>();
  }
  getIt.registerSingleton<ReminderSettings>(ReminderSettings());
  if (getIt.isRegistered<ReminderScheduler>()) {
    getIt.unregister<ReminderScheduler>();
  }
  getIt.registerSingleton<ReminderScheduler>(ReminderScheduler(
    settings: getIt<ReminderSettings>(),
    gateway: NoopNotificationGateway(),
  ));

  tester.view.physicalSize = size;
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
  // وقت حقيقي للتحميل + وقت الجولة (السقف ٥ ثواني).
  for (var i = 0; i < 14; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('أول تشغيل 420×900: مفاتيح ٣/٣ والجولة ٣ خطوات', (tester) async {
    await boot(tester, const Size(420, 900));
    expect(debugTourReadyCount, 3,
        reason: 'مفاتيح الجولة التلاتة لازم يترسموا على أول تشغيل');
    expect(debugTourSteps, 3,
        reason: 'الجولة لازم تبدأ بتلات خطوات، مش بخطوتين');
  });

  testWidgets('أول تشغيل 390×844: «تخطي» جوه الشاشة وبيضغط', (tester) async {
    await boot(tester, const Size(390, 844));
    expect(debugTourSteps, 3);

    final skip = find.text('تخطي');
    expect(skip, findsOneWidget);
    final rect = tester.getRect(skip);
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(844),
        reason: 'زر «تخطي» لازم يبقى جوه الشاشة (كان بيروح على y=1006)');
    expect(rect.left, greaterThanOrEqualTo(0));
    expect(rect.right, lessThanOrEqualTo(390));

    await tester.tap(skip);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('تخطي'), findsNothing,
        reason: 'الضغط على «تخطي» لازم يقفل الجولة');
  });

  testWidgets('«تخطي» بيعلّم أول تشغيل، فالجولة مش بترجع تاني', (tester) async {
    await boot(tester, const Size(390, 844));
    expect(debugTourSteps, 3);
    await tester.tap(find.text('تخطي'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final firstTime = await tester.runAsync(() => SharedPrefs.getIsFirstTime());
    expect(firstTime, isFalse,
        reason: 'بعد «تخطي» أول تشغيل بيتعلّم — وإلا الجولة هتظهر كل مرة');

    // تشغيل تاني بنفس التفضيلات: الجولة مش بتبدأ.
    debugTourSteps = -1;
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(debugTourSteps, -1,
        reason: 'الجولة ظهرت تاني رغم إن أول تشغيل اتعلّم');
    expect(find.text('تخطي'), findsNothing);
  });

  test('كل هدف في الجولة بيمكّن الضغط على التعتيم', () {
    // الحزمة: `enableOverlayTab` افتراضه false، ولما يكون false الـInkWell
    // بتاع التعتيم `onTap: null` — يعني ضغط التعتيم مابيعملش حاجة. وكارت
    // الخطوة عندنا فيه «تخطي» بس ومفيش «التالي»، فمن غير العلم ده المستخدم
    // بيشوف الخطوة الأولى بس.
    //
    // القياس على الشجرة نفسها لأن ضغط التعتيم في بيئة الاختبار ما وصلش
    // للـoverlay (جرّبته على نقطتين و٣ ضغطات)، فالحسم النهائي صورة جهاز.
    final source =
        File('lib/services/in_app_tour_target.dart').readAsStringSync();
    expect(source.contains('enableOverlayTab: true'), isTrue,
        reason: 'الهدف لازم يمكّن ضغط التعتيم، وإلا الخطوات ٢ و٣ مش بتوصل');
    expect(
        RegExp(r'positionedTourTargets[\s\S]*enableOverlayTab: target\.enableOverlayTab')
            .hasMatch(source),
        isTrue,
        reason: 'إعادة بناء الهدف لازم تنقل العلم، وإلا بيتشال في الطريق');
    final pkg =
        File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/'
                'tutorial_coach_mark-1.3.0/lib/src/target/target_focus.dart')
            .existsSync();
    // لو الحزمة مش موجودة (بيئة تانية) الاختبار مش بيدّعي حاجة عنها.
    if (pkg) {
      final target =
          File('${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev/'
                  'tutorial_coach_mark-1.3.0/lib/src/target/target_focus.dart')
              .readAsStringSync();
      expect(target.contains('this.enableOverlayTab = false'), isTrue,
          reason: 'الافتراضي في الحزمة false — ده أصل العيب');
    }
  });

  // ---------------------------------------------------------------------
  // تسلسل الجولة — مش عددها.
  //
  // ١٦ ديسمبر ٢٠٢٦، من صورة جهاز: الجولة **مش تلات خطوات**. التلات جمل
  // (الاستماع · السحب · الضغط المطول) بتترسم **مع بعض** في شاشة واحدة،
  // كنص أبيض عريان بلا كارت ولا سهم، والضغط على التعتيم بيقفل الجولة كلها.
  // والاختبار اللي فوق («٣ مفاتيح اترسموا و٣ خطوات بدأت») عدّى على الحالة
  // دي، لأن شاشة واحدة فيها تلات جمل بتدي نفس الأرقام.
  //
  // فالاختبار الصح بيسأل عن التسلسل: الخطوة ٢ مش موجودة قبل ما نتقدّم،
  // والخطوة ١ بتختفي بعده. متخطّى مؤقتًا لأن الجولة هتتبني من جديد على
  // كارت خطوة من التصميم — وده تسجيل للفجوة مش موافقة عليها.
  testWidgets('الجولة بتتقدّم خطوة خطوة: ١ موجودة و٢ مش موجودة قبل التقدم',
      (tester) async {
    await boot(tester, const Size(390, 844));
    expect(debugTourSteps, 3);

    // النصوص من app_ar.arb (tourListen · tourSwipe · tourHold · tourSearch).
    const step1 = 'اضغط للاستماع إلى السورة';
    const step1b = 'اسحب لأعلى لمزيد من الخيارات';
    const step1c = 'اضغط مطولًا لاختيار أكثر من سورة';
    const step2 = 'ابحث عن سورة';

    // كارت الخطوة الأولى: جملة واحدة بس. التلاتة اللي في نفس الكارت معناها
    // إن «الجولة» شاشة واحدة، وده اللي حصل على الجهاز.
    expect(find.text(step1), findsOneWidget);
    expect(find.text(step1b), findsNothing,
        reason:
            'كارت الخطوة ١ فيه جملة الخطوة ٢ كمان — دي شاشة واحدة مش تلات خطوات');
    expect(find.text(step1c), findsNothing,
        reason: 'كارت الخطوة ١ فيه جملة الخطوة ٣ كمان');

    // «التالي» موجود — التقديم مش بالضغط على التعتيم ولا على «تخطي».
    final next = find.text('التالي');
    expect(next, findsOneWidget, reason: 'مفيش زرار «التالي» في كارت الخطوة');
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text(step1), findsNothing);
    expect(find.text(step2), findsOneWidget);

    // مؤشر يقول للمستخدم إن الجولة تلات خطوات.
    expect(find.textContaining('٣/٣'), findsOneWidget,
        reason: 'مفيش مؤشر يقول للمستخدم إن الجولة تلات خطوات');
  },
      // متخطّى لحد ما الجولة تتبني على كارت خطوة من التصميم.
      skip: true);
}

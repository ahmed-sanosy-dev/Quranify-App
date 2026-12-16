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
  // الجولة = كارت واحد، مش تلات خطوات.
  //
  // ١٦ ديسمبر ٢٠٢٦، من صورة جهاز: التلات جمل (الاستماع · السحب · الضغط
  // المطول) بيترسموا مع بعض في شاشة واحدة. السبب في الكود: كارت الهدف
  // الأول في in_app_tour_target.dart فيه Column فيه التلات نصوص، فـ«٣
  // أهداف» رقم صح والجولة مش تلات خطوات. الاختبار القديم كان بيعدّ المفاتيح
  // فعدّى على النسخة المكسورة — وده بالظبط اللي بنكتب ضده.
  //
  // القرار (المصمم، ١٦ ديسمبر): كارت واحد بعنوان، تلات صفوف، و«فهمت»
  // واحدة تقفله نهائي. الاختبار بيسأل عن الكارت:
  //   • التلات جمل جوّه كارت واحد، ومرة واحدة كل واحدة.
  //   • مفيش كارت تاني ولا خطوة تانية — مفيش «التالي».
  //   • «فهمت» بيقفل الكارت، ومابيرجعش على التشغيل اللي بعده.
  //
  // متخطّى لحد ما الكارت يتبني من التصميم. سؤال لسه مفتوح للمصمم: التعتيم
  // بيغطي الشريط السفلي ولا لأ — الاختبار مش بيفترض حاجة فيه.
  testWidgets('الجولة كارت واحد: تلات صفوف و«فهمت» ويقفل نهائي',
      (tester) async {
    await boot(tester, const Size(390, 844));

    // النصوص من app_ar.arb: tourListen · tourSwipe · tourHold.
    const rows = [
      'اضغط للاستماع إلى السورة',
      'اسحب لأعلى لمزيد من الخيارات',
      'اضغط مطولًا لاختيار أكثر من سورة',
    ];
    for (final row in rows) {
      expect(find.text(row), findsOneWidget,
          reason: 'صف «$row» مش في الكارت (أو متكرر)');
    }

    // كارت واحد بس: مفيش «التالي» ولا مؤشر خطوات — مفيش خطوة تانية أصلًا.
    expect(find.text('التالي'), findsNothing,
        reason: 'فيه «التالي» — يعني لسه خطوات، والجولة بقت كارت واحد');
    expect(find.textContaining('٣/٣'), findsNothing,
        reason: 'فيه مؤشر خطوات في كارت واحد');

    // «فهمت» بيقفل.
    final done = find.text('فهمت');
    expect(done, findsOneWidget, reason: 'مفيش «فهمت» في الكارت');
    await tester.tap(done);
    await tester.pumpAndSettle();
    for (final row in rows) {
      expect(find.text(row), findsNothing,
          reason: 'الكارت لسه ظاهر بعد «فهمت»');
    }

    // ومابيرجعش على التشغيل اللي بعده.
    expect(await SharedPrefs.getIsFirstTime(), isFalse,
        reason: 'العلم لسه بيقول أول تشغيل — الكارت هيرجع تاني');
  },
      // متخطّى لحد ما كارت التصميم يوصل ويتبني.
      skip: true);
}

// الجولة = كارت واحد على أول تشغيل.
//
// ١٦ ديسمبر ٢٠٢٦ — من صورة جهاز: الجولة القديمة (تلات أهداف من
// `tutorial_coach_mark`) كانت بتترسم كشاشة واحدة فيها التلات جمل مع بعض، بلا
// كارت وبلا زرار. القرار: كارت واحد بعنوان وتلات صفوف و«فهمت».
//
// الاختبار بيسأل عن الكارت نفسه، مش عن عدد خطوات:
//   • التلات صفوف موجودين جوّه كارت واحد.
//   • مفيش «التالي» ولا مؤشر خطوات ولا «تخطي» — «فهمت» هي الخروج الوحيد.
//   • الكارت حافّته السفلية فوق شريط التنقل، فـ«فهمت» ما يقعش تحت الشريط.
//   • «فهمت» بيقفل، والعلم بيتحفظ، والكارت ما بيرجعش على التشغيل اللي بعده.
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
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// النصوص من app_ar.arb.
const title = 'ثلاث إيماءات على هذه الشاشة';
const subtitle = 'كل ما تحتاجه لبدء المراجعة';
const rowTitles = ['اضغط على السورة', 'اسحب السورة يمينًا', 'اضغط مطولًا'];
const rowSubs = [
  'افتح من حيث توقفت',
  'أضفها إلى قائمة التشغيل',
  'تحديد عدة سور لإضافتها للمفضلة أو القائمة',
];
const done = 'فهمت';

Future<void> boot(WidgetTester tester, Size size,
    {required bool firstTime}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'isFirstTime': firstTime,
  });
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
  // وقت حقيقي للتحميل + وقت ظهور الكارت.
  // مفيش `pumpAndSettle` هنا: فيه حركة في الشاشة مابتخلصش، فـsettle بيعلّق.
  for (var i = 0; i < 14; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  // إطار زيادة عشان انتقال الكارت (١٨٠ ملي) يخلص.
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('أول تشغيل: كارت واحد بتلات صفوف و«فهمت» — ومفيش خطوات',
      (tester) async {
    await boot(tester, const Size(390, 844), firstTime: true);

    expect(find.text(title), findsOneWidget, reason: 'عنوان الكارت مش ظاهر');
    expect(find.text(subtitle), findsOneWidget);
    for (final row in rowTitles) {
      expect(find.text(row), findsOneWidget, reason: 'صف «$row» مش في الكارت');
    }
    for (final sub in rowSubs) {
      expect(find.text(sub), findsOneWidget, reason: 'سطر «$sub» مش في الكارت');
    }

    // «فهمت» بس. مفيش «التالي»، ولا «تخطي» تاني، ولا مؤشر خطوات.
    expect(find.text(done), findsOneWidget, reason: 'مفيش «فهمت»');
    expect(find.text('التالي'), findsNothing);
    expect(find.text('تخطي'), findsNothing);
    expect(find.textContaining('٣/٣'), findsNothing);

    // الكارت حافّته السفلية فوق الشريط: «فهمت» ما يقعش تحت الشريط.
    final card = tester.getRect(find.byKey(const ValueKey<String>('tourCard')));
    final navTop =
        844 - TarteelTokens.navBarHeight - TarteelTokens.navBottomGap;
    expect(card.bottom, lessThanOrEqualTo(navTop),
        reason: 'حافة الكارت (${card.bottom}) تحت شريط التنقل (علوه $navTop) '
            '— «فهمت» هيقع تحت الشريط على شاشة قصيرة');
  });

  testWidgets('«فهمت» بيقفل الكارت والعلم بيتحفظ', (tester) async {
    await boot(tester, const Size(390, 844), firstTime: true);
    expect(find.text(title), findsOneWidget);

    await tester.tap(find.text(done));
    // الانتقال ١٨٠ ملي، وبعده إطار تاني عشان المسار يتشال من الشجرة.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(title), findsNothing,
        reason: 'الكارت لسه ظاهر بعد «فهمت»');
    expect(await SharedPrefs.getIsFirstTime(), isFalse,
        reason: 'العلم لسه بيقول أول تشغيل — الكارت هيرجع تاني');
  });

  testWidgets('ضغطة على التعتيم بتقفل الكارت', (tester) async {
    await boot(tester, const Size(390, 844), firstTime: true);
    expect(find.text(title), findsOneWidget);

    // فوق الكارت، في التعتيم (أقصى الشمال، بعيد عن أي عنصر في الصفحة).
    await tester.tapAt(const Offset(12, 220));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text(title), findsNothing, reason: 'التعتيم مش بيقفل الكارت');
  });

  testWidgets('مابيرجعش على التشغيل اللي بعده', (tester) async {
    await boot(tester, const Size(390, 844), firstTime: false);
    expect(find.text(title), findsNothing,
        reason: 'الكارت رجع على تشغيل مش أول — العلم مش محفوظ');
  });
}

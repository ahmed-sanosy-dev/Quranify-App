// R3 (١١ ديسمبر ٢٠٢٦): أول تشغيل كان بيدخل على شاشة معتّمة بلا «تخطي»، وأي
// ضغطة برة الهدف ممنوعة، فالمستخدم الجديد ما كانش يقدر يوصل للإعدادات.
// الاختبار ده بيثبت: مفيش حقل بحث بيفتح لوحده، الحلقة بتبدأ من الخطوة الأولى،
// وفيها «تخطي» بيخرج منها، وبعدها شريط التنقل بيشتغل.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

Future<void> pumpFirstRun(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{'isFirstTime': true});
  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  getIt.registerLazySingleton<PageManager>(() => PageManager());
  // شاشة الإعدادات بتقرأ ReminderSettings من GetIt وقت البناء.
  if (getIt.isRegistered<ReminderSettings>()) {
    getIt.unregister<ReminderSettings>();
  }
  getIt.registerLazySingleton<ReminderSettings>(() => ReminderSettings());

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
  // ٩ ثواني زي ما R3 قاس على الويب.
  for (var i = 0; i < 9; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  // ١٦ ديسمبر ٢٠٢٦: الجولة بقت كارت واحد، والخروج منه «فهمت» مش «تخطي».
  testWidgets('أول تشغيل: مفيش حقل بحث، وكارت الجولة ظاهر بمخرجه',
      (tester) async {
    await pumpFirstRun(tester);

    // ١) مفيش حقل بحث اتبني: الشرط _isSearching لسه false.
    expect(find.byType(TextField), findsNothing,
        reason: 'حقل البحث ما بيتبنيش غير لما _isSearching يبقى true');

    // ٢) كارت الجولة ظاهر، ومخرجه «فهمت» — كارت واحد مش خطوات.
    expect(find.text('ثلاث إيماءات على هذه الشاشة'), findsOneWidget,
        reason: 'كارت الجولة مش ظاهر على أول تشغيل');
    expect(find.text('فهمت'), findsOneWidget,
        reason: 'الكارت لازم يبقى فيه «فهمت»');
    expect(find.text('تخطي'), findsNothing,
        reason: '«تخطي» اتشال: «فهمت» هي الخروج الوحيد من الكارت');
  });

  testWidgets('«فهمت» بيقفل الكارت وشريط التنقل بيشتغل', (tester) async {
    await pumpFirstRun(tester);

    expect(find.text('فهمت'), findsOneWidget,
        reason: 'لازم يبقى فيه مخرج واضح من الكارت');

    await tester.tap(find.text('فهمت'));
    // الحلقة فيها حركة مستمرة، فـpumpAndSettle بيعلّق: بنمشي فريمات محددة.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // الكارت اختفى، وعلم أول تشغيل اتقفل.
    expect(find.text('فهمت'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('isFirstTime'), isFalse);

    // وشريط التنقل بقى شغال: تبويب الإعدادات بيفتح الشاشة.
    // ١٥ ديسمبر ٢٠٢٦: الشريط اتعاد بناؤه على الثيمات (`TarteelBottomNav`)،
    // وكل تبويب بقى عقدة سيمانتكس واحدة باسمه، فالضغط بقى بالاسم.
    await tester.tap(find.descendant(
      of: find.byType(TarteelBottomNav),
      matching: find.byIcon(Icons.settings),
    ));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(SettingsPage), findsOneWidget,
        reason: 'بعد «فهمت» لازم المستخدم يوصل للإعدادات');
  });
}

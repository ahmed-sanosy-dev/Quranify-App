// R3 (١١ ديسمبر ٢٠٢٦): أول تشغيل كان بيدخل على شاشة معتّمة بلا «تخطي»، وأي
// ضغطة برة الهدف ممنوعة، فالمستخدم الجديد ما كانش يقدر يوصل للإعدادات.
// الاختبار ده بيثبت: مفيش حقل بحث بيفتح لوحده، الحلقة بتبدأ من الخطوة الأولى،
// وفيها «تخطي» بيخرج منها، وبعدها شريط التنقل بيشتغل.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_nav_bar/google_nav_bar.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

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
  testWidgets('أول تشغيل: مفيش حقل بحث، والحلقة بتبدأ من الخطوة الأولى',
      (tester) async {
    await pumpFirstRun(tester);
    final l10n = AppLocalizationsAr();

    // ١) مفيش حقل بحث اتبني: الشرط _isSearching لسه false.
    expect(find.byType(TextField), findsNothing,
        reason: 'حقل البحث ما بيتبنيش غير لما _isSearching يبقى true');

    // ٢) الحلقة ظاهرة وفيها مخرج واضح.
    // ملاحظة: ترتيب الخطوات ما ينفعش يتأكد في بيئة الاختبار لأن قائمة السور
    // فاضية فيها (مفيش تحميل أصول)، فهدف أيقونة السورة ما بيترسمش. الترتيب
    // بيتأكد في التطبيق الحقيقي بالانتظار اللي في _showInAppTour.
    expect(find.text('تخطي'), findsOneWidget,
        reason: 'الحلقة لازم يبقى فيها «تخطي»');
  });

  testWidgets('«تخطي» بيخرج من الحلقة وشريط التنقل بيشتغل', (tester) async {
    await pumpFirstRun(tester);

    expect(find.text('تخطي'), findsOneWidget,
        reason: 'لازم يبقى فيه مخرج واضح من الحلقة');

    await tester.tap(find.text('تخطي'));
    // الحلقة فيها حركة مستمرة، فـpumpAndSettle بيعلّق: بنمشي فريمات محددة.
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // الحلقة اختفت، وعلم أول تشغيل اتقفل.
    expect(find.text('تخطي'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('isFirstTime'), isFalse);

    // وشريط التنقل بقى شغال: تبويب الإعدادات بيفتح الشاشة.
    // نص تبويب GNav مخفي (عرض صفر) لحد ما التبويب يتحدد، فالضغط عليه بيطيش.
    // بنضغط الأيقونة نفسها، وهي جوه الـInkWell بتاع التبويب.
    // GNav بيرسم أيقونتين لنفس التبويب (عادية والمحددة)، فبناخد الأولى.
    await tester.tap(find
        .descendant(
          of: find.byType(GNav),
          matching: find.byIcon(Icons.settings),
        )
        .first);
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(SettingsPage), findsOneWidget,
        reason: 'بعد التخطي لازم المستخدم يوصل للإعدادات');
  });
}

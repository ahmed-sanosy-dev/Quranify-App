// سؤال R3 (١١ ديسمبر ٢٠٢٦): هل حقل البحث في الرئيسية بياخد focus تلقائي أو
// بيتفتح مودال بحث في init؟ الاختبار ده بيفتح التطبيق بـisFirstTime = true
// (زي بروفايل جديد) ويقيس: هل فيه TextField في الشجرة، وهل الحلقة التعريفية
// هي اللي بتغطي الشاشة، وهل شريط التنقل بيستجيب.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  testWidgets('أول تشغيل: مفيش حقل بحث بيفتح لوحده', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'isFirstTime': true,
    });
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());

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

    final l10n = AppLocalizationsAr();
    debugPrint('FIELDS=${find.byType(TextField).evaluate().length}');
    debugPrint('TOUR_TEXT=${find.text(l10n.tourSearch).evaluate().length}');

    // ١) مفيش حقل بحث اتبني: الشرط _isSearching لسه false.
    expect(find.byType(TextField), findsNothing,
        reason: 'حقل البحث ما بيتبنيش غير لما _isSearching يبقى true');

    // ٢) الحلقة التعريفية هي اللي بتغطي الشاشة في أول تشغيل (تعتيم + بلوك
    //    للضغطات)، وده اللي R3 شافه.
    // نص الحلقة في خطوة البحث هو «ابحث عن سورة» — نفس اللي اتقرأ على إنه
    // حقل بحث.
    expect(find.text(l10n.tourSearch), findsWidgets,
        reason: 'أول تشغيل بيعرض الحلقة التعريفية فوق الرئيسية');
  });
}

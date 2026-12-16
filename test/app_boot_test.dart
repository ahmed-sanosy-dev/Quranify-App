import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

/// نسخة اختبارية لا تُشغّل مستمعات مشغّل الصوت (تحتاج قنوات منصة حقيقية).
class _TestPageManager extends PageManager {
  @override
  void init() {}
}

void main() {
  testWidgets('التطبيق يفتح بالعربي وباتجاه RTL وبتبويبات عربية',
      (tester) async {
    // الجولة التعريفية لا تُعرض في الاختبار.
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': false});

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
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));

    final BuildContext context = tester.element(find.byType(Scaffold).first);
    expect(Directionality.of(context), TextDirection.rtl);

    // ١٥ ديسمبر ٢٠٢٦: الشريط بقى عائم بأربع تبويبات، والتبويب المختار بس
    // هو اللي بيظهر باسمه (المصحف)، والباقي أيقونات بأسماء في السيمانتكس.
    final l10n = AppLocalizationsAr();
    // «المصحف» مرتين: اسم التبويب المختار في الشريط، وعنوان الشاشة فوق.
    expect(
        find.descendant(
            of: find.byType(TarteelBottomNav),
            matching: find.text(l10n.tabMushaf)),
        findsOneWidget);
    // ١٦ ديسمبر ٢٠٢٦: الأيقونات بقت عيلة واحدة مصمتة، فالساعة
    //  مش .
    expect(find.byIcon(Icons.access_time_filled), findsOneWidget);
    expect(find.byIcon(Icons.explore), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });
}

// تدقيق FR-24: قياس آلي بأدوات Flutter نفسها (مناطق اللمس، تسميات قارئ الشاشة،
// تباين النص) على الشاشات الأساسية. يطبع الأرقام ولا يفشل البناء، ليكون قياسًا
// قبل/بعد.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

Future<void> audit(WidgetTester tester, String screen) async {
  final guidelines = <String, AccessibilityGuideline>{
    'tap-target-48': androidTapTargetGuideline,
    'labeled': labeledTapTargetGuideline,
    'contrast': textContrastGuideline,
  };
  for (final entry in guidelines.entries) {
    try {
      await expectLater(tester, meetsGuideline(entry.value));
      // ignore: avoid_print
      print('AUDIT $screen ${entry.key} PASS');
    } catch (e) {
      final text = e.toString();
      final items = 'SemanticsNode#'.allMatches(text).length;
      // ignore: avoid_print
      print('AUDIT $screen ${entry.key} FAIL items=$items');
      // ignore: avoid_print
      print(text.split('\n').take(14).join('\n'));
    }
  }
}

void main() {
  testWidgets('تدقيق الوصولية على الشاشات الأساسية', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'isFirstTime': false});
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

    final l10n = AppLocalizationsAr();
    await audit(tester, 'surahs');

    // شاشة الإعدادات: النقر على نص التبويب لم ينقل الشاشة، فنجرّب أيقونة التبويب.
    await tester.tap(find.byIcon(Icons.settings).last);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    if (find.text(l10n.shareApp).evaluate().isEmpty) {
      // ignore: avoid_print
      print('AUDIT settings NOT-MEASURED');
    } else {
      await audit(tester, 'settings');
    }
  });
}

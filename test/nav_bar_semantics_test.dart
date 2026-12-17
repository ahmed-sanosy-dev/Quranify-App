// R6/المحاكي (١١ ديسمبر ٢٠٢٦): شريط التنقل السفلي كان بيرسم التبويبات بنفسه
// والنص عرض صفر للتبويب غير المحدد، فمفيش تبويب بيوصل لشجرة الإتاحة.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/page_manager.dart';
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

void main() {
  testWidgets('كل تبويب في الشريط عنده عقدة سيمانتكس باسمه', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': false});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());
    if (getIt.isRegistered<ReminderSettings>()) {
      getIt.unregister<ReminderSettings>();
    }
    getIt.registerLazySingleton<ReminderSettings>(() => ReminderSettings());

    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));

    final labels = <String>[];
    void walk(SemanticsNode node) {
      if (node.label.isNotEmpty) labels.add(node.label);
      node.visitChildren((child) {
        walk(child);
        return true;
      });
    }

    walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
    final l10n = AppLocalizationsAr();
    for (final tab in [
      l10n.tabFavoritesNav,
      l10n.tabPrayerTimes,
      l10n.tabMushaf,
      l10n.tabQibla,
      l10n.tabSettings,
    ]) {
      expect(labels, contains(tab),
          reason: 'تبويب «$tab» مش في الشجرة: $labels');
    }
    handle.dispose();
  });

  testWidgets('الضغط على تبويب في الشريط بيفتح شاشته', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': false});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());
    if (getIt.isRegistered<ReminderSettings>()) {
      getIt.unregister<ReminderSettings>();
    }
    getIt.registerLazySingleton<ReminderSettings>(() => ReminderSettings());

    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));

    final l10n = AppLocalizationsAr();
    await tester.tap(find.bySemanticsLabel(l10n.tabSettings).last);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(SettingsPage), findsOneWidget,
        reason: 'الضغط على التبويب لازم يفتح شاشته');
    handle.dispose();
  });
}

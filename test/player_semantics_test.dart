// عيب D4/R5: أزرار المشغّل كانت كلها بلا تسميات في شجرة الوصول.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  late FakeAudioHandler handler;
  late PageManager pageManager;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    handler = FakeAudioHandler();
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(handler);
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    pageManager = PageManager();
    getIt.registerSingleton<PageManager>(pageManager);
    pageManager.currentRecitator.value = Recitator(id: 92, name: 'ياسر الدوسري');
    pageManager.init();
  });

  testWidgets('أزرار المشغّل عندها تسميات عربية في شجرة الوصول', (tester) async {
    final semantics = tester.ensureSemantics();
    final shapes = ViewShapeProvider();
    await tester.pumpWidget(ChangeNotifierProvider<ViewShapeProvider>.value(
      value: shapes,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: const SurahPage(),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    for (final label in <String>[
      'رجوع',
      'قائمة التشغيل',
      'القارئ',
      'مؤقت النوم',
      'شريط التقدّم',
      'خلط عشوائي',
      'السورة السابقة',
      'السورة التالية',
      'تكرار',
    ]) {
      final found = find.byTooltip(label).evaluate().isNotEmpty ||
          find.bySemanticsLabel(label).evaluate().isNotEmpty;
      expect(found, isTrue, reason: 'الزر «$label» لازم يكون له تسمية');
    }
    semantics.dispose();
  });
}

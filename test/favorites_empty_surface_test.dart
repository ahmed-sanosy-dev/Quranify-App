// المفضلة الفاضية بقت من لغة الأسطح: صندوق ١٦٨ بنصوص التصميم النهائية.
//
// قبل كده كانت `Text` واحد بـ٢٠sp فيه السطرين ورا بعض — من غير صندوق ولا
// أيقونة، ومكتوب فيه «اضغط مطولًا» اللي مش بيضيف مفضلة.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  testWidgets('المفضلة الفاضية: صندوق الحالة بنص التصميم', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    if (!getIt.isRegistered<AudioHandler>()) {
      getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    }
    if (!getIt.isRegistered<PageManager>()) {
      getIt.registerLazySingleton<PageManager>(() => PageManager());
    }
    final theme = kTarteelThemeSet.first;
    await tester.pumpWidget(MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => ViewShapeProvider())],
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: buildTarteelTheme(
            palette: theme.palette, brightness: theme.brightness),
        home: Scaffold(
          body: SurahsPage(
            surahIconKey: GlobalKey(),
            surahs: const [],
            isFavoritesPage: true,
            isListView: true,
          ),
        ),
      ),
    ));
    await tester.pump();

    expect(find.byType(SurfaceStateBox), findsOneWidget,
        reason: 'المفضلة الفاضية مش بتستخدم صندوق الحالة');
    expect(tester.getSize(find.byType(SurfaceStateBox)).height,
        SurfaceTokens.stateBoxHeight);
    expect(find.text('لا توجد سور في المفضلة'), findsOneWidget);
    expect(find.text('اسحب السورة يمينًا ثم اختر «مفضلة»'), findsOneWidget);
    expect(find.textContaining('مطول'), findsNothing,
        reason: 'الضغط المطول مش بيضيف مفضلة — النص بيعلم إيماءة غلط');
  });
}

// R1 (١٢ ديسمبر ٢٠٢٦): بحث السور بنتيجة صفر كان بيعرض رسالة «لا مفضلة بعد»
// على المفضلة، وما كانش بيعرض أي حاجة على الرئيسية.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

class _T extends PageManager {
  @override
  void init() {}
}

Future<void> pump(WidgetTester tester,
    {required bool isFavoritesPage, required bool isSearching}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
  if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
  getIt.registerLazySingleton<PageManager>(() => _T());
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('ar'),
    home: Scaffold(
      body: SurahsPage(
        surahIconKey: GlobalKey(),
        surahs: const <Surah>[],
        isFavoritesPage: isFavoritesPage,
        isListView: true,
        isSearching: isSearching,
      ),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('بحث بصفر نتايج على الرئيسية بيعرض «مفيش نتايج»', (tester) async {
    await pump(tester, isFavoritesPage: false, isSearching: true);
    expect(find.text('مفيش نتايج'), findsOneWidget);
    expect(find.textContaining('لا مفضلة بعد'), findsNothing,
        reason: 'رسالة المفضلة مالهاش معنى في بحث');
  });

  // ١٦ ديسمبر ٢٠٢٦: رسالة المفضلة بقت صندوق الحالة من لغة الأسطح
  // («لا توجد سور في المفضلة» + «اسحب السورة يمينًا ثم اختر «مفضلة»»).
  testWidgets('مفضلة فاضية من غير بحث بيعرض رسالة المفضلة', (tester) async {
    await pump(tester, isFavoritesPage: true, isSearching: false);
    expect(find.text('لا توجد سور في المفضلة'), findsOneWidget);
    expect(find.text('مفيش نتايج'), findsNothing);
  });

  testWidgets('مفضلة فاضية مع بحث بيعرض «مفيش نتايج»', (tester) async {
    await pump(tester, isFavoritesPage: true, isSearching: true);
    expect(find.text('مفيش نتايج'), findsOneWidget);
  });
}

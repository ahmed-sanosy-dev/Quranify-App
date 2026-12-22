// قائمة خيارات السورة لازم تقول التكرار المضبوط دلوقتي.
//
// كانت بتعرض «تكرار الآية ٣ مرات» بنفس الشكل سواء التكرار ٣ أو مقفول، بينما
// شيت المشغّل (`_pickRepeat` في صفحة الصفحات) بيحطّ علامة على الخيار الحالي.
// الاتنين بيعرضوا نفس الخيارات، فالاختلاف كان بيخلّي المستخدم يفتح القائمة
// مرتين ليعرف هو ضابط إيه.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/mushaf_surah_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/verse_player.dart';
import 'package:quran_fi/services/verse_player_service.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_audio_handler.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;
  late MushafPages pages;
  late VersePlayer player;

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
    pages = await MushafPages.load(mushaf: mushaf);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    final handler = FakeAudioHandler();
    getIt.registerSingleton<AudioHandler>(handler);
    player = VersePlayer(
      handler: handler,
      resolveUrl: (s, a) async => Uri.parse('https://example.invalid/a.mp3'),
    )..wordByWord = false;
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    getIt.registerSingleton<VersePlayerService>(
        VersePlayerService(handler: handler, player: player));
  });

  tearDown(() {
    if (getIt.isRegistered<VersePlayerService>()) {
      getIt.unregister<VersePlayerService>();
    }
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
  });

  Widget host(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: child,
      );

  Future<void> openMenu(WidgetTester tester) async {
    await tester.pumpWidget(host(
      MushafSurahPage(mushaf: mushaf, surah: mushaf.surah(112)!, pages: pages),
    ));
    await tester.pump();
    await tester.tap(find.byTooltip('خيارات السورة'));
    await tester.pumpAndSettle();
  }

  testWidgets('تكرار ٣ → علامة على بند ٣ وبند واحد بس', (tester) async {
    player.setRepeat(3);
    await openMenu(tester);
    final tile = find.ancestor(
      of: find.text('تكرار الآية ٣ مرات'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: tile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
      reason: 'العلامة لازم تكون على بند ٣ نفسه',
    );
  });

  testWidgets('تكرار بلا نهاية → علامة على «بلا نهاية»', (tester) async {
    player.setRepeat(-1);
    await openMenu(tester);
    final tile = find.ancestor(
      of: find.text('تكرار الآية بلا نهاية'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: tile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
  });

  testWidgets('من غير تكرار → علامة على «إيقاف تكرار الآية»', (tester) async {
    player.setRepeat(0);
    await openMenu(tester);
    final tile = find.ancestor(
      of: find.text('إيقاف تكرار الآية'),
      matching: find.byType(ListTile),
    );
    expect(
      find.descendant(of: tile, matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
    // بند واحد بس معلّم في القائمة كلها.
    expect(
      find.descendant(
          of: find.byType(ListTile), matching: find.byIcon(Icons.check)),
      findsOneWidget,
    );
  });
}

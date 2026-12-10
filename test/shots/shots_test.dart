// التقاط صور الشاشات بأداة goldens (كثافة ٣ = الافتراضي في flutter_test).
// التشغيل: flutter test --update-goldens test/shots/shots_test.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

Future<void> loadFonts() async {
  final families = <String, List<String>>{
    'ReemKufi': [
      'assets/fonts/ReemKufi-Regular.ttf',
      'assets/fonts/ReemKufi-Bold.ttf',
    ],
    'IBMPlexSansArabic': [
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ],
  };
  final icons = FontLoader('MaterialIcons')
    ..addFont(File(
            '/downloads/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes()
        .then((b) => ByteData.view(b.buffer)));
  await icons.load();
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFonts);

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('khatma', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(const KhatmaPage()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('اختر وحدة الهدف').evaluate().isNotEmpty) break;
    }
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('khatma.png'));
  });

  testWidgets('about', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(const AboutPage()));
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -420));
    await tester.pump();
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('about.png'));
  });

  testWidgets('azkar open frames', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(const AzkarPage()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.byType(ListView).evaluate().isNotEmpty) break;
    }
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('frames/f00.png'));
    await tester.tap(find.byType(InkWell).first, warnIfMissed: false);
    for (var i = 1; i <= 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('frames/f0$i.png'));
    }
  });
}

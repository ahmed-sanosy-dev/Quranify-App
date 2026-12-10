// أداة صور: تلتقط شاشات حقيقية بدقة 3x وتكتب PNG (وإطارات GIF).
// تُشغَّل يدويًا: flutter test tool/shots_capture_test.dart
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/azkar_repository.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String outDir = '/downloads/shots';
const Size logical = Size(400, 800);
const double dpr = 3;

final GlobalKey rootKey = GlobalKey();

Future<void> loadFonts() async {
  final families = <String, List<String>>{
    'ReemKufi': [
      'assets/fonts/ReemKufi-Regular.ttf',
      'assets/fonts/ReemKufi-Medium.ttf',
      'assets/fonts/ReemKufi-Bold.ttf',
    ],
    'IBMPlexSansArabic': [
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      loader.addFont(rootBundle.load(p));
    }
    await loader.load();
  }
}

Future<void> shoot(WidgetTester tester, String name) async {
  await tester.pump();
  final boundary =
      rootKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final ui.Image image = await boundary.toImage(pixelRatio: dpr);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('$outDir/$name.png');
  file.writeAsBytesSync(data!.buffer.asUint8List());
  stdout.writeln('SHOT $name ${file.lengthSync()} bytes');
}

Widget app(Widget child) => RepaintBoundary(
      key: rootKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: child,
      ),
    );

Future<void> settleAzkar(WidgetTester tester) async {
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
    if (find.byType(ListView).evaluate().isNotEmpty) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Directory(outDir).createSync(recursive: true);

  late List<AzkarSection> sections;

  setUpAll(() async {
    await loadFonts();
    sections = await const AzkarRepository().load();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  void viewport(WidgetTester tester) {
    tester.view.physicalSize = Size(logical.width * dpr, logical.height * dpr);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('azkar list', (tester) async {
    viewport(tester);
    await tester.pumpWidget(app(const AzkarPage()));
    await settleAzkar(tester);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot(tester, 'azkar-list');
  });

  testWidgets('azkar section', (tester) async {
    viewport(tester);
    final section = sections.first;
    await tester.pumpWidget(app(AzkarSectionPage(section: section)));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await shoot(tester, 'azkar-section');
  });

  testWidgets('azkar open motion frames', (tester) async {
    viewport(tester);
    await tester.pumpWidget(app(const AzkarPage()));
    await settleAzkar(tester);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    final row = find.byType(InkWell).first;
    await tester.tap(row, warnIfMissed: false);
    var frame = 0;
    for (var ms = 0; ms <= 240; ms += 40) {
      await tester.pump(const Duration(milliseconds: 40));
      await shoot(tester, 'frame-${frame.toString().padLeft(2, '0')}');
      frame++;
    }
  });

  testWidgets('about', (tester) async {
    viewport(tester);
    await tester.pumpWidget(app(const AboutPage()));
    await tester.pump();
    // مرّر إلى فقرات الإسناد الجديدة
    await tester.drag(find.byType(ListView), const Offset(0, -430));
    await tester.pump();
    await shoot(tester, 'about-credits');
  });

  testWidgets('khatma', (tester) async {
    viewport(tester);
    await tester.pumpWidget(app(const KhatmaPage()));
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('اختر وحدة الهدف').evaluate().isNotEmpty) break;
    }
    await shoot(tester, 'khatma');
  });
}

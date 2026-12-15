// تدقيق باقي الأسطح على ٣٩٠×٨٤٤: كل سطح بيترسم ويصوّر PNG، وأي overflow بيفشل.
//
// الهدف: نمسك أي عنصر بيطلع برة الشاشة قبل ما حد يشوفه. الصور في /tmp/surfaces.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/asma_allah_page.dart';
import 'package:quran_fi/pages/hadith_page.dart';
import 'package:quran_fi/pages/qibla_page.dart';
import 'package:quran_fi/pages/radio_page.dart';
import 'package:quran_fi/pages/tasbih_page.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/pages/videos_page.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/compass.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/tasbih_state.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// مقاس شاشة أحمد: ٣٩٠×٨٤٤.
const Size kPhone390 = Size(390, 844);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late QuranMushaf mushaf;

  setUpAll(() async {
    // الخط العربي مش مربوط في الريبو، فبدون تحميله الصور بتطلع مربعات.
    final font = File('/tmp/f1.ttf');
    if (font.existsSync()) {
      final loader = FontLoader(TarteelTokens.bodyFontFamily)
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
    final icons = File(
        '/home/sandbox/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.view(icons.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  setUpAll(() async {
    mushaf = await const QuranRepository().load();
  });

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = kPhone390;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Widget host(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        theme: buildTarteelTheme(
          palette: TarteelTokens.dark,
          brightness: Brightness.dark,
        ),
        home: RepaintBoundary(child: child),
      );

  /// يحفظ صورة السطح ويرمي لو فيه استثناء رسم (overflow).
  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) {
      fail('$name: فيه استثناء أثناء الرسم: $exception');
    }
    final boundary = tester.binding.renderViewElement?.findRenderObject();
    if (boundary is! RenderObject) return;
    final repaint = _findRepaintBoundary(boundary);
    if (repaint == null) return;
    await tester.runAsync(() async {
      final image = await repaint.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      final dir = Directory('/tmp/surfaces');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$name.png')
          .writeAsBytesSync(Uint8List.view(data.buffer));
    });
  }

  testWidgets('الراديو ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const RadioPage()));
    await settle(tester);
    await capture(tester, '390-radio');
  });

  testWidgets('الفيديوهات ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const VideosPage()));
    await settle(tester);
    await capture(tester, '390-videos');
  });

  testWidgets('الحديث ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const HadithPage()));
    await settle(tester);
    await capture(tester, '390-hadith');
  });

  testWidgets('أسماء الله ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(const AsmaAllahPage()));
    await settle(tester);
    await capture(tester, '390-asma');
  });

  testWidgets('التسبيح ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    if (!getIt.isRegistered<TasbihState>()) {
      getIt.registerLazySingleton<TasbihState>(() => TasbihState());
    }
    await tester.pumpWidget(host(const TasbihPage()));
    await settle(tester);
    await capture(tester, '390-tasbih');
  });

  testWidgets('فهرس المصحف ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    await tester.pumpWidget(host(MushafPagesPage(mushaf: mushaf)));
    await settle(tester);
    await capture(tester, '390-mushaf-pages');
  });

  testWidgets('القبلة ٣٩٠×٨٤٤', (tester) async {
    await phone(tester);
    // القبلة بتقرا حسّاس البوصلة: بنمرّر تيار جاهز بدل الحزمة.
    await tester.pumpWidget(host(
      QiblaPage(readings: const Stream<CompassReading>.empty()),
    ));
    await settle(tester);
    await capture(tester, '390-qibla');
  });
}

/// أول RepaintBoundary تحت الجذر (اللي بنلفّ بيه الشاشة).
RenderRepaintBoundary? _findRepaintBoundary(RenderObject root) {
  RenderRepaintBoundary? found;
  void visit(RenderObject node) {
    if (found != null) return;
    if (node is RenderRepaintBoundary) {
      found = node;
      return;
    }
    node.visitChildren(visit);
  }

  visit(root);
  return found;
}

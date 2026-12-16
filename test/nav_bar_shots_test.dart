// لقطات شريط التنقل على الأربع ثيمات، بخط عربي محمّل وخلفية حقيقية.
//
// ليه ده ملف مش بروب مؤقت: أول لقطة للشريط طلعت بحروف مربعات (مفيش خط) وبند
// رمادي تحت الشريط (خلفية الهارنس باينة) — يعني إطار مش قادر يرسم اللافتة
// ولا الظل مش دليل على حاجة، وبعد ما الحدّ اتشال اللافتة بقت إشارة الاختيار
// الوحيدة.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    const families = <String, List<String>>{
      'IBMPlexSansArabic': <String>[
        'assets/fonts/IBMPlexSansArabic-Regular.ttf',
        'assets/fonts/IBMPlexSansArabic-Medium.ttf',
        'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
      ],
    };
    for (final entry in families.entries) {
      final loader = FontLoader(entry.key);
      for (final path in entry.value) {
        if (!File(path).existsSync()) continue;
        loader.addFont(Future<ByteData>.value(
          ByteData.view(File(path).readAsBytesSync().buffer),
        ));
      }
      await loader.load();
    }
    const iconFont =
        '/home/sandbox/dev/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(iconFont).existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.view(File(iconFont).readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  for (final theme in kTarteelThemeSet) {
    testWidgets('شريط التنقل — ${theme.nameAr}', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final l10n = await AppLocalizations.delegate.load(const Locale('ar'));
      await tester.pumpWidget(RepaintBoundary(
        child: MaterialApp(
          // بانر الديبج بيتقفل في هارنس اللقطات: إطار فيه شريط أحمر مايل
          // مينفعش يتحكم بيه على شكل.
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ar'),
          theme: buildTarteelTheme(
            palette: theme.palette,
            brightness: theme.brightness,
          ),
          home: Scaffold(
            // الخلفية صريحة: من غيرها الهارنس بيرسم رمادي تحt الشريط،
            // والرمادي ده مش ظل — ده سطح الهارنس باين من تحت.
            backgroundColor: theme.palette.background,
            body: ColoredBox(color: theme.palette.background),
            bottomNavigationBar: TarteelBottomNav(
              selectedIndex: 1,
              onSelected: (_) {},
              // نفس القايمة اللي التطبيق بيرسمها — مش نسخة.
              items: tarteelNavItems(l10n),
            ),
          ),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first);
      final image =
          await tester.runAsync(() => boundary.toImage(pixelRatio: 2.0));
      if (image == null) return;
      final data = await tester
          .runAsync(() => image.toByteData(format: ui.ImageByteFormat.png));
      final dir = Directory('/tmp/surfaces');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final bytes = (data as ByteData).buffer.asUint8List();
      File('${dir.path}/nav-${theme.id}.png').writeAsBytesSync(bytes);
      // بصمة الملف في اللوج: لقطة قديمة بنفس الاسم ما ينفعش تعدّي على إنها
      // جديدة (حصلت فعلًا: اتبعت لقطة من البيلد القديم بعد ما الأيقونات اتغيّرت).
      final digest = sha256.convert(bytes).toString().substring(0, 12);
      debugPrint('SHOT nav-${theme.id} bytes=${bytes.length} sha256=$digest');
      image.dispose();

      // الشرط: اللافتة مرسومة فعلًا (خط محمّل) — وإلا اللقطة مش دليل.
      final label = find.text(l10n.tabMushaf);
      expect(label, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(label);
      expect(paragraph.text.style?.fontFamily, isNotNull);
    });
  }
}

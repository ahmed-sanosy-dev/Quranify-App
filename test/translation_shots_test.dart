// صور للمراجعة البصرية على «ورق المصحف» (الثيم الفاتح): بطاقة الآية بصف
// الترجمة، وسطح الترجمة على أسوأ حالة ٥٩:٢٣. بتترسم ٣٩٠×٨٤٤ منطقي و٢× بكسل،
// وبتتحفظ في /tmp/review.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/translation_verse_page.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';

/// تحميل خطوط التطبيق في بيئة الاختبار.
///
/// من غير كده الحروف بتطلع مربعات (مفيش خط محمّل)، فالصورة تثبت التخطيط بس
/// ومش تصلح لمراجعة بصرية للنص. الخطوط من `assets/fonts` نفسه.
Future<void> loadAppFonts() async {
  const families = {
    'IBMPlexSansArabic': [
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ],
    'Amiri': ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf'],
    'ReemKufi': [
      'assets/fonts/ReemKufi-Regular.ttf',
      'assets/fonts/ReemKufi-Medium.ttf',
      'assets/fonts/ReemKufi-Bold.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
  // أيقونات Material من SDK نفسه. من غيرها أيقونات البطاقة بتطلع مربعات
  // فاضية (tofu) — صورة بأيقونات مكسورة مش دليل على شكل السطح.
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
          ByteData.view(icons.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  }
}

void main() {
  const shotKey = Key('shot');

  Widget host(Widget child) => RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTarteelTheme(
            palette: kWaraqTheme.palette,
            brightness: Brightness.light,
          ),
          home: child,
        ),
      );

  // نفس قاعدة صور المراجعة: الملف بيتكتب على الـrunner ويضيع بعده، فالصورة
  // بتطلع برضه في اللوج base64 على فرع التدقيق — وإلا الصورة بتتولد وتختفي
  // ومش بتوصل حد.
  final logShots =
      (Platform.environment['GITHUB_REF'] ?? '').contains('player-audit');

  Future<void> capture(WidgetTester tester, String name) async {
    final exception = tester.takeException();
    if (exception != null) fail('$name: استثناء أثناء الرسم: $exception');
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
    Uint8List? png;
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) return;
      png = Uint8List.view(data.buffer);
      final dir = Directory('/tmp/review');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      File('${dir.path}/$name.png').writeAsBytesSync(png!);
    });
    if (png == null || !logShots) return;
    final b64 = base64Encode(png!);
    // ignore: avoid_print
    print('B64_BEGIN $name bytes=${png!.length} chars=${b64.length}');
    for (var i = 0; i < b64.length; i += 120) {
      // ignore: avoid_print
      print('B64 ${b64.substring(i, math.min(i + 120, b64.length))}');
    }
    // ignore: avoid_print
    print('B64_END $name');
  }

  Future<void> phone(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  final metaJson = jsonDecode(
    File('assets/translations/english_saheeh/meta.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final meta = TranslationMeta.fromJson(metaJson);
  final textJson = jsonDecode(
    File('assets/translations/english_saheeh/text.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  /// النص العثماني من `assets/quran/quran-uthmani.txt` نفسه — مش آية مكتوبة
  /// بإيدي. (كان في الصورة الأولى نص ناقص لأني كتبت نص تجريبي، والقص كان
  /// في بيانات الاختبار مش في التطبيق.)
  String uthmaniOf(int surah, int ayah) {
    for (final line
        in File('assets/quran/quran-uthmani.txt').readAsLinesSync()) {
      final parts = line.split('|');
      if (parts.length >= 3 &&
          int.tryParse(parts[0]) == surah &&
          int.tryParse(parts[1]) == ayah) {
        return parts[2];
      }
    }
    throw StateError('آية مش موجودة: $surah:$ayah');
  }

  Map<String, dynamic> ayahOf(int surah, int ayah) {
    final s = (textJson['surahs'] as List)
            .firstWhere((item) => (item as Map<String, dynamic>)['s'] == surah)
        as Map<String, dynamic>;
    return (s['ayat'] as List)
            .firstWhere((item) => (item as Map<String, dynamic>)['a'] == ayah)
        as Map<String, dynamic>;
  }

  // صورة البطاقة على «ورق المصحف» اتشالت: كانت بطاقة عايمة على خلفية فاضية
  // (بالظبط العيب اللي الأب رفضه ٢٤ ديسمبر)، وأيقوناتها كانت مربعات لأن خط
  // MaterialIcons ما كانش محمّل. البطاقة بتتصوّر **فوق صفحة القراءة** في
  // `review_shots_test` (سطح `verse-options-card`)، والثيم الفاتح بيتصوّر هنا
  // على سطح الترجمة.

  testWidgets('سطح الترجمة ٥٩:٢٣ — ورق المصحف', (tester) async {
    await tester.runAsync(loadAppFonts);
    await phone(tester);
    final raw = ayahOf(59, 23);
    await tester.pumpWidget(host(TranslationVersePage(
      // النص الكامل من ملف القرآن نفسه (١٧٩ حرف) — مش آية مكتوبة بإيدي.
      verse: QuranVerse(
        surah: 59,
        ayah: 23,
        uthmani: uthmaniOf(59, 23),
        simple: 'هو الله الذي لا اله الا هو',
      ),
      translated: TranslatedVerse(
        text: raw['t'] as String,
        footnotes: raw['f'] as String?,
      ),
      meta: meta,
      surahName: 'الحشر',
    )));
    await tester.pumpAndSettle();
    await capture(tester, 'translation-surface-59-23-parchment');
  });
}

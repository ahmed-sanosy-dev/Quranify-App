// ٢١ ديسمبر ٢٠٢٦ — عيب «الكلمة المظللة مش مقروءة».
//
// السبب كان الغسيل مطبوع مرتين: خلفية على الـ`TextSpan` + مستطيل الرسّام،
// الاتنين ٠٫٢٦، فالألفا الفعلية على الشاشة ~٠٫٤٥ أزرق مشبع.
//
// الاختبار ده بيقيس اللون بالبكسل: بكسل جوه الحشوة (برّه صندوق الحرف، جوه
// المستطيل المرسوم) لازم يساوي دمج لون التمييز على لون الصفحة بشفافية ٠٫١٥
// — مش ٠٫٢٦ ولا ٠٫٤٥. أي رجوع في الألفا بيفشل هنا قبل ما يبان في صورة.
//
// وخلفية الـspan نفسها محروسة في `mushaf_word_highlight_test.dart`
// (`backgroundColor` لازم يفضل null على كل span) — الطبقتين الاتنين مع بعض
// بيمسكوا العيب من الطرفين.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/mushaf_page_text.dart';
import 'package:quran_fi/components/mushaf_verse_spans.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const base = Color(0xFFF8F7EF);
  const primary = Color(0xFF1E443B);
  const colors = ColorScheme.light(primary: primary);
  const alpha = 0.15;

  late List<QuranVerse> verses;
  setUpAll(() async {
    final mushaf = await const QuranRepository().load();
    verses = mushaf.versesOf(2).skip(1).take(4).toList();
    final font = File('assets/fonts/IBMPlexSansArabic-Regular.ttf');
    if (font.existsSync()) {
      final loader = FontLoader(TarteelTokens.bodyFontFamily)
        ..addFont(Future<ByteData>.value(
          ByteData.view(font.readAsBytesSync().buffer),
        ));
      await loader.load();
    }
  });

  testWidgets('الغسيل طبقة واحدة بشفافية ٠٫١٥ (مقيس بالبكسل)', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetDevicePixelRatio);

    final key = GlobalKey();
    final built = buildMushafVerseText(
      verses: verses,
      colors: colors,
      fontSize: 20,
      highlighted: (surah: verses.first.surah, ayah: verses.first.ayah),
      highlightedWord: 3,
      style: VerseHighlightStyle.color,
      wordWashAlpha: alpha,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: base,
        body: Center(
          child: SizedBox(
            width: 360,
            child: RepaintBoundary(
              key: key,
              // الخلفية جوّه الـRepaintBoundary: من غيرها الصورة بتطلع
              // شفافة (RGB أصفار = أسود)، فالقياس كان بيقارن حبر أسود بخلفية
              // ورقية — ٦٢٤ فرق.
              child: ColoredBox(
                color: base,
                child: MushafPageText(
                  spans: built.spans,
                  marks: built.marks,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 20,
                    height: 1.6,
                    color: colors.onSurface,
                  ),
                  textAlign: TextAlign.center,
                  accent: primary,
                  highlightStyle: VerseHighlightStyle.color,
                  washAlpha: alpha,
                ),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    final rects = MushafPageText.debugLastWordRects;
    expect(rects, isNotNull);
    expect(rects, isNotEmpty, reason: 'الكلمة الجارية لازم يكون لها مستطيل');

    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // `toImage` لازم يتم في runAsync: في الزمن الوهمي بتاع flutter_test
    // الفيوتشر بيفضل معلّق للأبد (الاختبار كان بيخلص بـtimeout ١٠ دقايق).
    late Uint8List data;
    late int width;
    late int height;
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      expect(bytes, isNotNull);
      data = bytes!.buffer.asUint8List();
      width = image.width;
      height = image.height;
    });

    final rect = rects!.first;
    // **فحص ألفا في الهارنس نفسه:** أي لقطة من RepaintBoundary من غير خلفية
    // بتطلع (0,0,0,0)، وقراءة RGB بس بتخليها «أسود» — وده كان بيخلّي القياس
    // يقارن حبر أسود بخلفية ورقية. لو الصورة كلها شفافة، نفشل فورًا برسالة
    // واضحة بدل ما نفشل بأرقام مضللة.
    var opaque = 0;
    for (var i = 3; i < data.length; i += 4) {
      if (data[i] != 0) opaque++;
    }
    expect(opaque, greaterThan(data.length ~/ 4 ~/ 2),
        reason: 'اللقطة شفافة/شبه شفافة — الخلفية مش جوّه RepaintBoundary');

    // بنمسح شريط الحشوة (٤ أفقي / ٢ رأسي حوالين صندوق الحرف) وبندوّر على
    // أقرب بكسل للدمج المتوقع. العيّنة الواحدة بتقع على حبر الحرف في الخط
    // العربي (اتقاست: ٢١١ فرق)، فالمسح بيدّي حكم ثابت مش حظ.
    final band = <List<int>>[];
    for (var y = rect.top.round() - 2; y <= rect.top.round() + 1; y++) {
      for (var x = rect.left.round() - 4; x <= rect.right.round() + 4; x++) {
        if (y < 0 || y >= height || x < 0 || x >= width) continue;
        final i = (y * width + x) * 4;
        band.add(<int>[data[i], data[i + 1], data[i + 2]]);
      }
    }
    expect(band, isNotEmpty, reason: 'شريط الحشوة لازم يكون جوه الصورة');

    Color blend(double a) => Color.fromARGB(
          255,
          (base.red * (1 - a) + primary.red * a).round(),
          (base.green * (1 - a) + primary.green * a).round(),
          (base.blue * (1 - a) + primary.blue * a).round(),
        );

    final expected = blend(alpha);
    final doubled = blend(alpha * 2);

    int dist(Color a, Color b) =>
        (a.red - b.red).abs() + (a.green - b.green).abs() + (a.blue - b.blue).abs();

    var best = 999;
    var bestToDoubled = 0;
    for (final px in band) {
      final c = Color.fromARGB(255, px[0], px[1], px[2]);
      final d = dist(c, expected);
      if (d < best) {
        best = d;
        bestToDoubled = dist(c, doubled);
      }
    }
    expect(best, lessThanOrEqualTo(18),
        reason: 'مفيش بكسل في الحشوة بيساوي دمج ٠٫١٥ — الغسيل اتغيّر');
    expect(bestToDoubled, greaterThan(18),
        reason: 'أقرب بكسل للغسيل المزدوج ٠٫٣٠ — طبقة زيادة رجعت');
  });
}

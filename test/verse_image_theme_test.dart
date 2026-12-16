// صورة مشاركة الآية بألوان الثيم المختار.
//
// قبل كده كانت ١٠٨٠×١٣٥٠ بباليت غامق ثابت (٥ ألوان مكتوبة بإيد)، فمستخدم
// «ورق المصحف» أو «نيلي» كان بيشارك بوستر غامق مش شبه تطبيقه — وهي الحاجة
// الوحيدة اللي بتطلع بره التطبيق. الاختبار بيقرا البكسل من الصورة نفسها،
// مش من شكل الكود.
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  const verse = QuranVerse(
    surah: 112,
    ayah: 1,
    uthmani: 'قُلْ هُوَ اللَّهُ أَحَدٌ',
    simple: 'قل هو الله احد',
  );

  /// لون بكسل واحد من الصورة (x,y).
  Future<(int, int, int)> pixel(List<int> png, int x, int y, int width) async {
    final codec = await ui.instantiateImageCodec(png as dynamic);
    final frame = await codec.getNextFrame();
    final data =
        await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    frame.image.dispose();
    final bytes = data!;
    final i = (y * width + x) * 4;
    return (bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
  }

  (int, int, int) rgb(int argb) =>
      ((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF);

  testWidgets('الصورة بتاخد ألوان الثيم: parchment فاتحة والليل غامقة',
      (tester) async {
    late List<int> parchment;
    late List<int> dark;
    await tester.runAsync(() async {
      parchment = await VerseImageRenderer(palette: kWaraqTheme.palette).render(
        verse: verse,
        surahName: 'الإخلاص',
      );
      dark = await VerseImageRenderer(palette: kMihrabTheme.palette).render(
        verse: verse,
        surahName: 'الإخلاص',
      );
    });

    // أعلى الصورة = `surface` بتاع الثيم (بداية التدرّج).
    final lightTop =
        await tester.runAsync(() => pixel(parchment, 540, 4, 1080));
    final darkTop = await tester.runAsync(() => pixel(dark, 540, 4, 1080));

    final lightExpected = rgb(kWaraqTheme.palette.surface.toARGB32());
    final darkExpected = rgb(kMihrabTheme.palette.surface.toARGB32());

    // فرق صغير مسموح: التدرّج بيبدأ من `surface` في أول بكسل.
    void near((int, int, int) got, (int, int, int) want, String name) {
      final channels = <String, (int, int)>{
        'R': (got.$1, want.$1),
        'G': (got.$2, want.$2),
        'B': (got.$3, want.$3),
      };
      for (final entry in channels.entries) {
        expect((entry.value.$1 - entry.value.$2).abs(), lessThan(6),
            reason: '$name: قناة ${entry.key} = ${entry.value.$1} '
                'والمتوقع ${entry.value.$2}');
      }
    }

    near(lightTop!, lightExpected, 'parchment');
    near(darkTop!, darkExpected, 'الليل');
    // والاتنين مش نفس الصورة.
    expect(parchment, isNot(equals(dark)),
        reason: 'الثيمين طلعوا نفس الصورة — الباليت الثابت رجع');
  });

  test('من غير ثيم: الباليت القديم (توافق) مش بينكسر', () async {
    final bytes = await const VerseImageRenderer().render(
      verse: verse,
      surahName: 'الإخلاص',
    );
    expect(bytes.length, greaterThan(20000));
  });
}

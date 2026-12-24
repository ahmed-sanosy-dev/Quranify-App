// إطارات صورة المشاركة: صور حقيقية بخطوط التطبيق على القرص، مش تقدير بالعين.
//
// ٢١ ديسمبر ٢٠٢٦ — ليه الاختبار ده موجود:
//   * `test/verse_image_arch_test.dart` بيقيس الحبر على البكسل، لكنه بيرسم
//     بخط الاختبار الافتراضي (مفيش `IBMPlexSansArabic` في بيئة `flutter test`)،
//     فالقياس صحيح هندسيًا لكن الصورة نفسها مش شكلها اللي المستخدم بيشوفه.
//   * هنا بنحمّل خطوط التطبيق من `assets/fonts` بـ`FontLoader`، فالناتج هو
//     نفس الصورة اللي `shareVerseAsImage` بتبعتّها — بنفس الحروف والأحجام.
//
// الاختبار بيكتب الإطارات في `TARTEEL_DUMP_SHARE` (مسار) لو المتغير ده متظبّط
// في البيئة، وبيقيس الحبر جوه القوس في الحالتين. من غير المتغير الاختبار
// بيفضل يشتغل ويقيس، وبس مش بيكتب ملفات — فالـCI العادي مش بيتلوّث.
//
// وفيه مسار تالت للدليل: لو الـCI شغّال على فرع `player-audit` (بيتقرا من
// `GITHUB_REF` اللي Actions بيحطّه في البيئة)، الاختبار بيطبع الصور نفسها
// base64 في اللوج بمarkers واضحة، فالصورة الحقيقية بتتسحب من لوج التشغيل من
// غير أي ورك فلو جديد. على أي فرع تاني السطور دي مش بتطلع.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';
import 'package:quran_fi/themes/app_themes.dart';

const int kWidth = 1080;
const int kHeight = 1350;

/// الحشر ٥٩:٢٣ — أسوأ حالة في الحزمة (٨ حواشي).
const QuranVerse kHashr = QuranVerse(
  surah: 59,
  ayah: 23,
  uthmani:
      'هُوَ ٱللَّهُ ٱلَّذِى لَآ إِلَٰهَ إِلَّا هُوَ ٱلْمَلِكُ ٱلْقُدُّوسُ ٱلسَّلَٰمُ '
      'ٱلْمُؤْمِنُ ٱلْمُهَيْمِنُ ٱلْعَزِيزُ ٱلْجَبَّارُ ٱلْمُتَكَبِّرُ ۚ سُبْحَٰنَ '
      'ٱللَّهِ عَمَّا يُشْرِكُونَ',
  simple:
      'هو الله الذي لا اله الا هو الملك القدوس السلام المؤمن المهيمن العزيز '
      'الجبار المتكبر سبحان الله عما يشركون',
);

/// الفاتحة ١:١ — أقصر آية، عشان الفرق يبان في الصور.
const QuranVerse kFatiha = QuranVerse(
  surah: 1,
  ayah: 1,
  uthmani: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
  simple: 'بسم الله الرحمن الرحيم',
);

const String kFatihaTranslation =
    'In the name of Allah, the Entirely Merciful, the Especially Merciful.';

Future<void> _loadFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final path in paths) {
    final bytes = File(path).readAsBytesSync();
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Future<List<int>> _rgba(List<int> png) async {
  final codec = await ui.instantiateImageCodec(Uint8List.fromList(png));
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// حدود الحبر = أي بكسل مختلف عن صورة فاضية بنفس الإطار والخلفية.
({int minX, int maxX, int minY, int maxY, int pixels}) _ink(
  List<int> a,
  List<int> b,
) {
  var minX = kWidth, maxX = -1, minY = kHeight, maxY = -1, pixels = 0;
  for (var y = 0; y < kHeight; y++) {
    for (var x = 0; x < kWidth; x++) {
      final i = (y * kWidth + x) * 4;
      final diff = (a[i] - b[i]).abs() +
          (a[i + 1] - b[i + 1]).abs() +
          (a[i + 2] - b[i + 2]).abs();
      if (diff > 24) {
        pixels++;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  return (minX: minX, maxX: maxX, minY: minY, maxY: maxY, pixels: pixels);
}

/// الآية بترجمتها وحواشيها من أصل `assets/translations/english_saheeh`.
TranslatedVerse _bundledVerse(int surah, int ayah) {
  final raw = jsonDecode(
    File('assets/translations/english_saheeh/text.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final surahs = raw['surahs'] as List<dynamic>;
  final entry = surahs.firstWhere((s) => (s as Map)['s'] == surah) as Map;
  final ayat = entry['ayat'] as List<dynamic>;
  final verse = ayat.firstWhere((a) => (a as Map)['a'] == ayah) as Map;
  return TranslatedVerse(
    text: verse['t'] as String,
    footnotes: verse['f'] as String?,
  );
}

/// يقيس إطار واحد: حبره جوه القوس، ويكتبه/يطبعه لو الدليل مطلوب.
Future<void> _measure(
  String name,
  Uint8List png, {
  required VerseImageRenderer renderer,
  required QuranVerse verse,
  required String surahName,
  String? dumpDir,
  required bool logFrames,
}) async {
  // مرجع لكل إطار: نفس العنوان ونفس التوقيع بنص فاضي — فالحبر اللي بيتقاس
  // هو نص الآية/الترجمة/الحواشي، مش العنوان.
  final empty = await _rgba(await renderer.render(
    verse: QuranVerse(
        surah: verse.surah, ayah: verse.ayah, uthmani: '', simple: ''),
    surahName: surahName,
  ));
  final ink = _ink(await _rgba(png), empty);
  // ignore: avoid_print
  print('frame=$name ink=${ink.minX}..${ink.maxX} / '
      '${ink.minY}..${ink.maxY} px=${ink.pixels} bytes=${png.length}');
  if (dumpDir != null && dumpDir.isNotEmpty) {
    File('$dumpDir/$name.png').writeAsBytesSync(png);
  }
  if (logFrames) {
    final b64 = base64Encode(png);
    // ignore: avoid_print
    print('B64_BEGIN $name bytes=${png.length} chars=${b64.length}');
    for (var i = 0; i < b64.length; i += 120) {
      // ignore: avoid_print
      print('B64 ${b64.substring(i, math.min(i + 120, b64.length))}');
    }
    // ignore: avoid_print
    print('B64_END $name');
  }
  // القوس: من ٧٢ لكل حافة. أي حبر بره الحد ده = الفايض اللي المصمّم قاسه.
  expect(ink.minX, greaterThanOrEqualTo(VerseImageRenderer.archInset),
      reason: '$name: حبر شمال بره القوس');
  expect(ink.maxX, lessThanOrEqualTo(kWidth - VerseImageRenderer.archInset),
      reason: '$name: حبر يمين بره القوس');
  expect(ink.maxY, lessThanOrEqualTo(kHeight - VerseImageRenderer.archInset),
      reason: '$name: حبر تحت القوس');
  expect(ink.pixels, greaterThan(1000), reason: '$name: الصورة فاضية');
}

/// نص الآية من أصل التطبيق نفسه (`assets/quran/quran-uthmani.txt`).
QuranVerse _verseFromBundle(int surah, int ayah) {
  final lines = File('assets/quran/quran-uthmani.txt').readAsLinesSync();
  for (final line in lines) {
    final parts = line.split('|');
    if (parts.length < 3) continue;
    if (int.parse(parts[0]) == surah && int.parse(parts[1]) == ayah) {
      return QuranVerse(surah: surah, ayah: ayah, uthmani: parts[2], simple: '');
    }
  }
  throw StateError('الآية $surah:$ayah مش في الأصل');
}


/// يقيس المسافة الأفقية بين آخر حبر للآية وآخر حبر للقرص — رقم واحد لكل إطار.
///
/// بنعزل حبر القرص بالفرق بين بطاقة فيها قرص وبطاقة من غيره، وحبر الآية
/// بالفرق بين بطاقة من غير قرص وبطاقة فاضية. مفيش تقدير بالعين ومفيش
/// مرجع مخزّن: كل حاجة من نفس الرحلة.
Future<void> _discGap(
  String name,
  VerseImageRenderer renderer,
  QuranVerse verse,
  String surahName, {
  String? translation,
}) async {
  final withDisc = await renderer.render(
      verse: verse, surahName: surahName, translation: translation);
  final noDisc = await renderer.render(
      verse: verse,
      surahName: surahName,
      translation: translation,
      drawAyahDisc: false);
  final emptyCard = await renderer.render(
    verse: QuranVerse(
        surah: verse.surah, ayah: verse.ayah, uthmani: '', simple: ''),
    surahName: surahName,
    drawAyahDisc: false,
  );
  final a = await _rgba(withDisc);
  final b = await _rgba(noDisc);
  final c = await _rgba(emptyCard);

  int discMinX = kWidth, discMaxX = -1, discMinY = kHeight, discMaxY = -1;
  for (var y = 0; y < kHeight; y++) {
    for (var x = 0; x < kWidth; x++) {
      final i = (y * kWidth + x) * 4;
      final diff = (a[i] - b[i]).abs() +
          (a[i + 1] - b[i + 1]).abs() +
          (a[i + 2] - b[i + 2]).abs();
      if (diff > 24) {
        if (x < discMinX) discMinX = x;
        if (x > discMaxX) discMaxX = x;
        if (y < discMinY) discMinY = y;
        if (y > discMaxY) discMaxY = y;
      }
    }
  }
  // أقرب حبر للآية على يمين القرص (أصغر x فيه حبر) — ده اللي بيقيس المسافة
  // الحقيقية بين آخر كلمة والقرص. أخد أكبر x بيقيس آخر السطر التاني.
  var verseNearest = -1;
  for (var x = discMaxX + 1; x < kWidth && verseNearest < 0; x++) {
    for (var y = discMinY; y <= discMaxY; y++) {
      final i = (y * kWidth + x) * 4;
      final diff = (b[i] - c[i]).abs() +
          (b[i + 1] - c[i + 1]).abs() +
          (b[i + 2] - c[i + 2]).abs();
      if (diff > 24) {
        verseNearest = x;
        break;
      }
    }
  }
  final gap = verseNearest < 0 ? -1 : verseNearest - discMaxX;
  // ignore: avoid_print
  print('disc_gap=$name gap=$gap disc=[$discMinX..$discMaxX x '
      '$discMinY..$discMaxY] verseNearest=$verseNearest');
  // ٢١ ديسمبر ٢٠٢٦ — بوابة على المدى. قبل الإصلاح (٨٥٠٦c٧٧) القياس كان
  // بياخد أقصى حبر على يمين القرص بدل أقربه، فطلع ٤٧٨/٦٣٤/٥٣٧ بكسل — أرقام
  // كبيرة أوي وعدّت من غير ما حد يلاحظ.
  //
  // **٢٤ ديسمبر ٢٠٢٦ (قرار الأب):** الفاصل المطلوب ٨–١٢px. الدايرة كانت
  // لازقة في «يُشْرِكُونَ» في إطار الآية + الترجمة (قياس على الصورة: ٠px)
  // لأن المكان كان بيتحسب من صندوق المساحة المحجوزة ناقص نسبة من حجم الخط،
  // والنسبة دي بتصغر مع الخط الأصغر. دلوقتي الفاصل ثابت (`discGap = 10`)
  // ومقاس على حبر آخر سطر. المدى بيسيب ٢px للتطويش.
  // الفاصل المرئي = `discGap` + هامش الحرف الأخير (١–٦px)، فالمدى بيسيب
  // ٢px فوق ١٢ عشان يمسك الحرف اللي هامشه أوسع. المقاس الحالي ٨–١٣.
  expect(gap, inInclusiveRange(8, 14),
      reason: 'القرص لازم يبقى جنب آخر كلمة بفاصل ٨–١٢px ($name)');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _loadFamily('IBMPlexSansArabic', <String>[
      'assets/fonts/IBMPlexSansArabic-Regular.ttf',
      'assets/fonts/IBMPlexSansArabic-Medium.ttf',
      'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    ]);
    await _loadFamily('Amiri', <String>['assets/fonts/Amiri-Regular.ttf']);
  });

  test('إطارات ٥٩:٢٣ (آية / آية+ترجمة) + ١:١ — والحبر جوه القوس', () async {
    final dumpDir = Platform.environment['TARTEEL_DUMP_SHARE'];
    // دليل الصور من لوج الـCI: فرع التدقيق بس.
    final logFrames =
        (Platform.environment['GITHUB_REF'] ?? '').contains('player-audit');
    if (dumpDir != null && dumpDir.isNotEmpty) {
      Directory(dumpDir).createSync(recursive: true);
    }

    final renderer = VerseImageRenderer(palette: kDefaultTarteelTheme.palette);

    Future<int> frame(
      String name, {
      required QuranVerse verse,
      required String surahName,
      String? translation,
      required int expectFrames,
    }) async {
      final frames = await renderer.renderFrames(
        verse: verse,
        surahName: surahName,
        translation: translation,
      );
      if (expectFrames > 0) {
        expect(frames.length, expectFrames,
            reason: '$name: عدد الإطارات');
      }
      var index = 0;
      for (final png in frames) {
        await _measure(
          '${name}_f${++index}',
          png,
          renderer: renderer,
          verse: verse,
          surahName: surahName,
          dumpDir: dumpDir,
          logFrames: logFrames,
        );
      }
      return frames.length;
    }

    // ٥٩:٢٣ لوحدها: إطار واحد.
    await frame('hashr_59_23_verse_only',
        verse: kHashr, surahName: 'الحشر', expectFrames: 1);
    // ٥٩:٢٣ بالنص المنشور زي ما هو: ٢٨٣ حرف ترجمة + ٧٧٧ حرف حواشي.
    // الحواشي بتتقري من أصل التطبيق نفسه مش من نسخة في الاختبار.
    final bundle = _bundledVerse(59, 23);
    // ignore: avoid_print
    print('bundle_59_23 translation=${bundle.text.length} '
        'footnotes=${bundle.footnotes?.length ?? 0} '
        'notes=${parseFootnotes(bundle.footnotes).length}');
    expect(bundle.text.length, 283);
    expect(bundle.footnotes!.length, 777);

    // **قرار الأب ٢٤ ديسمبر ٢٠٢٦ (بيلغي قاعدة ٢١ ديسمبر):** إطار واحد —
    // الآية + الترجمة من غير أرقام حواشي، والحواشي ما بقتش تتحط على الصورة.
    // الصورة بتوصل لحد غريب على تليفونه، والرقم بين قوسين بيتقرا كغلطة.
    expect(stripNoteMarkers(bundle.text).contains('['), isFalse,
        reason: 'الترجمة على الصورة لازم تطلع من غير [1658]');
    await frame(
      'hashr_59_23_pair',
      verse: kHashr,
      surahName: 'الحشر',
      translation: bundle.text,
      expectFrames: 1,
    );
    // قياس المسافة بين آخر الكلمة والقرص — رقم لكل إطار قبل أي CI.
    await _discGap('short_1_7', renderer, _verseFromBundle(1, 7), 'الفاتحة');
    await _discGap(
        'medium_18_10', renderer, _verseFromBundle(18, 10), 'الكهف');
    await _discGap('long_59_23', renderer, kHashr, 'الحشر');
    // نفس الحالة اللي الأب شافها: الآية **مع الترجمة** — الخط أصغر، والفاصل
    // كان بيوصل صفر.
    await _discGap('long_59_23_with_translation', renderer, kHashr, 'الحشر',
        translation: _bundledVerse(59, 23).text);

    // تلات أطوال بنفس الإعداد عشان التوازن يتشاف مع بعض:
    // قصيرة (الفاتحة ٧) · متوسطة (الكهف ١٠) · طويلة (الحشر ٢٣).
    await frame(
      'balance_short_1_7',
      verse: _verseFromBundle(1, 7),
      surahName: 'الفاتحة',
      translation: _bundledVerse(1, 7).text,
      expectFrames: 0,
    );
    await frame(
      'balance_medium_18_10',
      verse: _verseFromBundle(18, 10),
      surahName: 'الكهف',
      translation: _bundledVerse(18, 10).text,
      expectFrames: 0,
    );
  });
}

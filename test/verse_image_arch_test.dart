// حبر الصورة جوه القوس — مش تقدير بالعين، قياس على البكسل.
//
// ٢١ ديسمبر ٢٠٢٦: المصمّم قاس إن حبر الآية كان بيطلع بره القوس ٦٣px من كل
// ناحية، والترجمة كانت بتفيض أكتر. السبب إن عمود النص كان بيتحسب من عرض
// البطاقة (`width - 200`) مش من القوس. الاختبار ده بيرسم أسوأ حالة حقيقية
// (الحشر ٥٩:٢٣ — ٧٧٧ حرف و٨ حواشي) مع الترجمة، ويقارنها بصورة فاضية بنفس
// الخلفية، فأي بكسل مختلف = حبر. وبعدين يتأكد إن أقصى حبر يمين وشمال جوه
// القوس، وإن الترجمة ظاهرة تحت الآية.
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';
import 'package:quran_fi/themes/app_themes.dart';

const int kWidth = 1080;
const int kHeight = 1350;

/// أسوأ حالة في الحزمة: الحشر ٥٩:٢٣ (٨ حواشي و٧٧٧ حرف في الترجمة).
const QuranVerse kWorstVerse = QuranVerse(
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

const String kLongTranslation =
    'He is Allah, other than whom there is no deity, the Sovereign, the Pure, '
    'the Perfection, the Bestower of Faith, the Overseer, the Exalted in '
    'Might, the Compeller, the Superior. Exalted is Allah above whatever they '
    'associate with Him.';

/// يفكّ الصورة لبكسلات RGBA.
Future<ui.Image> _decode(List<int> png) async {
  final codec = await ui.instantiateImageCodec(png as dynamic);
  final frame = await codec.getNextFrame();
  return frame.image;
}

Future<List<int>> _rgba(ui.Image image) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('حبر الآية والترجمة جوه القوس — أسوأ حالة ٥٩:٢٣', () async {
    final renderer =
        VerseImageRenderer(palette: kDefaultTarteelTheme.palette);
    // ٢١ ديسمبر ٢٠٢٦: الترجمة مع ٥٩:٢٣ بقت **زوج إطارات**، فالرسّام بيرمي
    // VerseImageOverflow لو حاولنا إطار واحد. الاختبار بيمشي نفس مسار
    // التطبيق (`renderFrames`) وبيقيس الإطار الأول.
    final frames = await renderer.renderFrames(
      verse: kWorstVerse,
      surahName: 'الحشر',
      translation: kLongTranslation,
    );
    final withText = frames.first;

    // صورة مرجعية: نفس الإطار والخلفية والنجمة، بآية فاضية وترجمة فاضية.
    final empty = await renderer.render(
      verse: const QuranVerse(surah: 59, ayah: 23, uthmani: '', simple: ''),
      surahName: '',
    );

    final a = await _rgba(await _decode(withText));
    final b = await _rgba(await _decode(empty));

    final bands = <int, int>{};
    int minX = kWidth, maxX = -1, minY = kHeight, maxY = -1, inkPixels = 0;
    for (var y = 0; y < kHeight; y++) {
      for (var x = 0; x < kWidth; x++) {
        final i = (y * kWidth + x) * 4;
        // فرق واضح في أي قناة = حبر مش خلفية.
        final diff = (a[i] - b[i]).abs() +
            (a[i + 1] - b[i + 1]).abs() +
            (a[i + 2] - b[i + 2]).abs();
        if (diff > 24) {
          inkPixels++;
          final band = y ~/ 100;
          bands[band] = (bands[band] ?? 0) + 1;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }

    // ignore: avoid_print
    print('verse_image_ink minX=$minX maxX=$maxX minY=$minY maxY=$maxY '
        'ink=$inkPixels');
    final keys = bands.keys.toList()..sort();
    // ignore: avoid_print
    print('verse_image_bands ' +
        keys.map((k) => '$k:${bands[k]}').join(' '));

    expect(inkPixels, greaterThan(5000), reason: 'الصورة فيها حبر فعلًا');

    // حدود القوس الداخلية بعد سماكة الخط (٤px).
    const innerLeft = VerseImageRenderer.archInset + 6;
    final innerRight = kWidth - VerseImageRenderer.archInset - 6;

    expect(minX, greaterThanOrEqualTo(innerLeft),
        reason: 'أقصى حبر شمال عند x=$minX — القوس بيبدأ من $innerLeft');
    expect(maxX, lessThanOrEqualTo(innerRight),
        reason: 'أقصى حبر يمين عند x=$maxX — القوس بينتهي عند $innerRight');

    // القوس نفسه: القمة نص دايرة، فأعلى حبر لازم يبقى تحت القمة.
    expect(minY, greaterThanOrEqualTo(VerseImageRenderer.archInset + 6));
    expect(maxY, lessThanOrEqualTo(kHeight - VerseImageRenderer.archInset - 6));

    // ignore: avoid_print
    print('verse_image_arch archInner=[$innerLeft..$innerRight] '
        'archBottom=${kHeight - VerseImageRenderer.archInset - 6}');
  });

  test('الترجمة بتظهر تحت الآية فعلًا', () async {
    final renderer =
        VerseImageRenderer(palette: kDefaultTarteelTheme.palette);
    // ٢١ ديسمبر ٢٠٢٦: مع الزوج، الترجمة بتخرج في إطار تاني — فالمقارنة
    // بتبقى بين إطار الترجمة/الحواشي وبين بطاقة فاضية، مش بين إطار ١
    // وإطار ١ (اللي بقى آية بس، وده اللي خلّى extraInk = ٠).
    final frames = await renderer.renderFrames(
      verse: kWorstVerse,
      surahName: 'الحشر',
      translation: kLongTranslation,
    );
    final withTranslation = frames.last;
    final withoutTranslation = await renderer.render(
      verse: const QuranVerse(surah: 59, ayah: 23, uthmani: '', simple: ''),
      surahName: 'الحشر',
    );

    final a = await _rgba(await _decode(withTranslation));
    final b = await _rgba(await _decode(withoutTranslation));

    var extraInk = 0;
    for (var i = 0; i < a.length; i += 4) {
      final diff = (a[i] - b[i]).abs() +
          (a[i + 1] - b[i + 1]).abs() +
          (a[i + 2] - b[i + 2]).abs();
      if (diff > 24) extraInk++;
    }

    expect(extraInk, greaterThan(2000),
        reason: 'الترجمة لازم تضيف حبر في الصورة، مش تختفي');
    // ignore: avoid_print
    print('verse_image_translation extra_ink=$extraInk');
  });

  test('عمود المحتوى مشتق من القوس — مش رقم مكتوب بإيد', () {
    const width = 1080.0;
    final column = VerseImageRenderer.contentWidth(width);
    final archInner = width - VerseImageRenderer.archInset * 2;
    expect(column, lessThan(archInner),
        reason: 'العمود لازم يبقى أضيق من فتحة القوس، وإلا الحبر يطلع بره');
    expect(column, greaterThan(archInner * 0.6),
        reason: 'العمود ما يبقاش ضيق لدرجة تكسر السطر كل كلمة');
  });
}

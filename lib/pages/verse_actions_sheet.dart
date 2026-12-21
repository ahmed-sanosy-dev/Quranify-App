import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/pages/tafsir_sheet.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/verse_image_renderer.dart';
import 'package:quran_fi/services/verse_favorites.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// نص مشاركة/نسخ آية واحدة: الآية ثم مرجعها.
String verseShareText({
  required QuranVerse verse,
  required String surahName,
}) =>
    '${verse.uthmani} ﴿${arabicDigits(verse.ayah)}﴾\n'
    'سورة $surahName — الآية ${arabicDigits(verse.ayah)}';

/// نسخ نص الآية مع رسالة تأكيد. مشترك بين قائمة الآية وبطاقة الخيارات.
Future<void> copyVerseToClipboard(
  BuildContext context, {
  required QuranVerse verse,
  required String surahName,
}) async {
  await Clipboard.setData(ClipboardData(
    text: verseShareText(verse: verse, surahName: surahName),
  ));
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text('اتنسخت الآية ${arabicDigits(verse.ayah)}'),
    duration: const Duration(seconds: 2),
  ));
}

/// مشاركة نص الآية.
Future<void> shareVerseText({
  required QuranVerse verse,
  required String surahName,
}) async {
  await SharePlus.instance.share(
    ShareParams(text: verseShareText(verse: verse, surahName: surahName)),
  );
}

/// مشاركة الآية كصورة PNG.
///
/// [translation] اختيارية: لو موجودة بتتحط تحت الآية بنفس عرض العمود.
/// الترجمة **ما تمنعش المشاركة**: لو مش متاحة (شبكة/كاش) بنشارك الآية لوحدها.
Future<void> shareVerseAsImage({
  required QuranVerse verse,
  required String surahName,
  required TarteelPalette palette,
  String? translation,
  String? footnotes,
}) async {
  // الصورة بألوان الثيم المختار: اللي بيشوفها بره التطبيق لازم تشبه اللي
  // جواه.
  final frames = await VerseImageRenderer(palette: palette).renderFrames(
    verse: verse,
    surahName: surahName,
    translation: translation,
    footnotes: footnotes,
  );
  // إطار واحد عادةً، وزوج (آية + ترجمة) لما الآية والترجمة ما يدخلوش إطار
  // واحد بحجم مقروء — الحشر ٥٩:٢٣ مثلًا. الزوج بيتشارك مع بعض في مشاركة
  // واحدة، فاللي بيستقبلها بيشوف الاتنين ورا بعض.
  final files = <XFile>[
    for (var i = 0; i < frames.length; i++)
      XFile.fromData(
        frames[i],
        mimeType: 'image/png',
        name: i == 0
            ? 'ayah-${verse.surah}-${verse.ayah}.png'
            : 'ayah-${verse.surah}-${verse.ayah}-${i + 1}.png',
      ),
  ];
  await SharePlus.instance.share(ShareParams(
    files: files,
    text: 'سورة $surahName — الآية ${arabicDigits(verse.ayah)}',
  ));
}

/// حفظ/شيل الآية مع رسالة تأكيد. بيرجّع الحالة الجديدة.
Future<bool> toggleVerseSaved(
  BuildContext context, {
  required QuranVerse verse,
  VerseFavorites favorites = const VerseFavorites(),
}) async {
  final added = await favorites.toggle(verse.surah, verse.ayah);
  if (!context.mounted) return added;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text(added
        ? 'اتحفظت الآية ${arabicDigits(verse.ayah)}'
        : 'شيلنا الآية ${arabicDigits(verse.ayah)} من المحفوظ'),
    duration: const Duration(seconds: 2),
  ));
  return added;
}

/// ورقة التفسير لآية واحدة.
void openVerseTafsirSheet(
  BuildContext context, {
  required QuranVerse verse,
  QuranMushaf? mushaf,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => TafsirSheet(verses: <QuranVerse>[verse], mushaf: mushaf),
  );
}

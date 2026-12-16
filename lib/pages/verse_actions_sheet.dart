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
Future<void> shareVerseAsImage({
  required QuranVerse verse,
  required String surahName,
  TarteelPalette? palette,
}) async {
  // الصورة بألوان الثيم المختار: اللي بيشوفها بره التطبيق لازم تشبه اللي
  // جواه.
  final bytes = await VerseImageRenderer(palette: palette).render(
    verse: verse,
    surahName: surahName,
  );
  await SharePlus.instance.share(ShareParams(
    files: <XFile>[
      XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'ayah-${verse.surah}-${verse.ayah}.png',
      ),
    ],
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

/// قائمة إجراءات الآية: الدوس على أي آية في صفحة القراءة يفتحها.
///
/// الإجراءات: تشغيل الآية (لو اتوفّر `onPlay`) · تفسير · نسخ · مشاركة · حفظ.
class VerseActionsSheet extends StatefulWidget {
  const VerseActionsSheet({
    super.key,
    required this.verse,
    required this.surahName,
    this.mushaf,
    this.onPlay,
    this.favorites = const VerseFavorites(),
    this.onShareImage,
  });

  final QuranVerse verse;
  final String surahName;
  final QuranMushaf? mushaf;

  /// تشغيل الآية. لو null (الصوت لسه مش متوصل) الزر ما بيظهرش أصلًا.
  final Future<void> Function()? onPlay;

  final VerseFavorites favorites;

  /// مشاركة الآية كصورة. الاختبارات بتمرر نسخة بتسجّل النداء بدل المشاركة.
  final Future<void> Function()? onShareImage;

  @override
  State<VerseActionsSheet> createState() => _VerseActionsSheetState();
}

class _VerseActionsSheetState extends State<VerseActionsSheet> {
  bool? _saved;

  @override
  void initState() {
    super.initState();
    widget.favorites
        .contains(widget.verse.surah, widget.verse.ayah)
        .then((value) {
      if (mounted) setState(() => _saved = value);
    });
  }

  void _close() {
    if (mounted) Navigator.of(context).pop();
  }

  void _notify(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(
      text: verseShareText(verse: widget.verse, surahName: widget.surahName),
    ));
    _close();
    _notify('اتنسخت الآية ${arabicDigits(widget.verse.ayah)}');
  }

  Future<void> _share() async {
    final text =
        verseShareText(verse: widget.verse, surahName: widget.surahName);
    _close();
    await SharePlus.instance.share(ShareParams(text: text));
  }

  Future<void> _toggleSaved() async {
    final added =
        await widget.favorites.toggle(widget.verse.surah, widget.verse.ayah);
    if (!mounted) return;
    setState(() => _saved = added);
    _close();
    _notify(added
        ? 'اتحفظت الآية ${arabicDigits(widget.verse.ayah)}'
        : 'شيلنا الآية ${arabicDigits(widget.verse.ayah)} من المحفوظ');
  }

  Future<void> _shareImage() async {
    _close();
    final handler = widget.onShareImage ?? _shareImageDefault;
    await handler();
  }

  Future<void> _shareImageDefault() async {
    final bytes = await const VerseImageRenderer().render(
      verse: widget.verse,
      surahName: widget.surahName,
    );
    await SharePlus.instance.share(ShareParams(
      files: <XFile>[
        XFile.fromData(
          bytes,
          mimeType: 'image/png',
          name: 'ayah-${widget.verse.surah}-${widget.verse.ayah}.png',
        ),
      ],
      text:
          'سورة ${widget.surahName} — الآية ${arabicDigits(widget.verse.ayah)}',
    ));
  }

  void _tafsir() {
    _close();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (_) => TafsirSheet(
        verses: <QuranVerse>[widget.verse],
        mushaf: widget.mushaf,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final play = widget.onPlay;
    return SafeArea(
      // القائمة زادت لأكتر من ٥ إجراءات: بقت قابلة للتمرير عشان ما تتقصّش
      // على الشاشات القصيرة (اختبار ٦٠٠ بكسل كان بيفشل بـoverflow).
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceLg,
                TarteelTokens.spaceMd,
                TarteelTokens.spaceLg,
                TarteelTokens.spaceSm,
              ),
              child: Text(
                'سورة ${widget.surahName} · الآية ${arabicDigits(widget.verse.ayah)}',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.primary,
                ),
              ),
            ),
            if (play != null)
              ListTile(
                leading: const Icon(Icons.play_circle_outline),
                title: const Text('تشغيل الآية'),
                onTap: () async {
                  _close();
                  await play();
                },
              ),
            ListTile(
              leading: const Icon(Icons.menu_book_outlined),
              title: const Text('تفسير'),
              onTap: _tafsir,
            ),
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: const Text('نسخ'),
              onTap: _copy,
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('مشاركة'),
              onTap: _share,
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('مشاركة كصورة'),
              onTap: _shareImage,
            ),
            ListTile(
              leading:
                  Icon(_saved == true ? Icons.bookmark : Icons.bookmark_border),
              title: Text(_saved == true ? 'شيل من المحفوظ' : 'حفظ'),
              onTap: _toggleSaved,
            ),
            // هامش تحت آخر سطر: بلاها «حفظ» بيلزق في حد الشاشة.
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}

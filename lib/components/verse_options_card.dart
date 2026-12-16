import 'package:flutter/material.dart';

import 'package:quran_fi/themes/tarteel_tokens.dart';

/// خيارات الآية كبطاقة مثبّتة على الآية نفسها (مواصفات التصميم §١٩٫٥).
///
/// مش bottom sheet: مفيش مقبض سحب ولا امتداد من حافة الشاشة. البطاقة بتتثبّت
/// ١٨dp تحت الآية الملموسة، والتعتييم بيخفت حوالين الآية وبيسيبها بألوانها
/// الكاملة — فالسطح بيتقري كأنه ضوء على الآية مش طبقة فوقها.
enum VerseOption { play, tafsir, copy, share, save }

class VerseOptionsCard extends StatelessWidget {
  const VerseOptionsCard({
    super.key,
    required this.onPick,
  });

  static const double height = 70;
  static const double radius = 20;
  static const double sideInset = 16;
  static const double anchorGap = 18;
  static const double itemWidth = 64;

  final void Function(VerseOption option) onPick;

  static const List<({VerseOption option, String label, IconData icon})> items =
      <({VerseOption option, String label, IconData icon})>[
    (option: VerseOption.play, label: 'تشغيل الآية', icon: Icons.play_arrow),
    (
      option: VerseOption.tafsir,
      label: 'تفسير',
      icon: Icons.menu_book_outlined
    ),
    (option: VerseOption.copy, label: 'نسخ', icon: Icons.copy_outlined),
    (option: VerseOption.share, label: 'مشاركة', icon: Icons.ios_share),
    (option: VerseOption.save, label: 'حفظ', icon: Icons.bookmark_border),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: colors.primary.withValues(alpha: 0.18)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x80000000),
            blurRadius: 44,
            offset: Offset(0, 20),
          ),
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            for (final item in items)
              _OptionItem(
                item: item,
                accent: item.option == VerseOption.play,
                onTap: () => onPick(item.option),
              ),
          ],
        ),
      ),
    );
  }
}

class _OptionItem extends StatelessWidget {
  const _OptionItem({
    required this.item,
    required this.accent,
    required this.onTap,
  });

  final ({VerseOption option, String label, IconData icon}) item;
  final bool accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = accent ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      button: true,
      label: item.label,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: SizedBox(
          width: VerseOptionsCard.itemWidth,
          // مسافة لمس ٤٨ على الأقل (تدقيق الإتاحة بيفشل تحتها).
          height: 48,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تعتييم بفتحة على الآية، وبطاقة تحتها.
class _ScrimPainter extends CustomPainter {
  _ScrimPainter({
    required this.scrim,
    required this.cutOut,
    required this.border,
  });

  final Color scrim;
  final Rect? cutOut;
  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final hole = cutOut;
    final path = hole == null
        ? full
        : Path.combine(
            PathOperation.difference,
            full,
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                hole.inflate(2),
                const Radius.circular(14),
              )),
          );
    canvas.drawPath(path, Paint()..color = scrim);
    if (hole != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(hole.inflate(2), const Radius.circular(14)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = border,
      );
    }
  }

  @override
  bool shouldRepaint(_ScrimPainter old) =>
      old.scrim != scrim || old.cutOut != cutOut || old.border != border;
}

/// يفتح بطاقة خيارات الآية تحت [anchor] (مكان الآية على الشاشة).
///
/// لو مفيش مساحة تحت الآية، البطاقة بتطلع فوقها بنفس المسافة (١٨dp) بدل ما
/// تغطّي الآية أو تخرج برّه الشاشة.
Future<VerseOption?> showVerseOptionsCard(
  BuildContext context, {
  required Rect? anchor,
}) {
  final colors = Theme.of(context).colorScheme;
  final light = Theme.of(context).brightness == Brightness.light;
  final scrim = light ? const Color(0x5716211D) : const Color(0x9E030A08);
  return showGeneralDialog<VerseOption>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'إغلاق',
    barrierColor: Colors.transparent,
    transitionDuration: TarteelTokens.motion,
    pageBuilder: (dialogContext, _, __) {
      final media = MediaQuery.of(dialogContext);
      final size = media.size;
      final maxWidth = size.width - VerseOptionsCard.sideInset * 2;
      var top =
          (anchor?.bottom ?? size.height / 2) + VerseOptionsCard.anchorGap;
      if (top + VerseOptionsCard.height > size.height - media.padding.bottom) {
        // مفيش مساحة تحت: فوق الآية بنفس المسافة.
        top = (anchor?.top ?? size.height / 2) -
            VerseOptionsCard.anchorGap -
            VerseOptionsCard.height;
      }
      top = top.clamp(media.padding.top + 8,
          size.height - media.padding.bottom - VerseOptionsCard.height - 8);
      // Material شفاف: البطاقة فيها InkResponse، و`showGeneralDialog`
      // مابيوفرش Material زي ما الـbottom sheet بيعمل.
      return Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(dialogContext).pop(),
                child: CustomPaint(
                  painter: _ScrimPainter(
                    scrim: scrim,
                    cutOut: anchor,
                    border: colors.primary.withValues(alpha: 0.22),
                  ),
                ),
              ),
            ),
            Positioned(
              left: VerseOptionsCard.sideInset,
              width: maxWidth,
              top: top,
              child: VerseOptionsCard(
                onPick: (option) => Navigator.of(dialogContext).pop(option),
              ),
            ),
          ],
        ),
      );
    },
  );
}

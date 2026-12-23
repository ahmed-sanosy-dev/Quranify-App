import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// أشكال قائمة السور الثلاثة الجديدة (قرار أحمد 9 ديسمبر 2026).
///
/// كل شكل يرجع Sliver حتى يبقى رأس الصفحة وقائمة «اتسمع قريبًا» فوقه.
/// زر القلب موجود في كل شكل، والاسم العربي هو الأساس والاسم الإنجليزي تحته
/// أو أصغر منه، والأسماء الطويلة تتقلّص بدل أن تُقطع.
/// نص السطر الصغير في البطاقة المصغّرة: الرقم العربي ثم الاسم العربي.
/// عيب R5-٢ كان «١ · Al-Fatihah»: رقم عربي واسم لاتيني في نفس السطر.
String surahCardCaption(Surah surah) =>
    '${arabicDigits(surah.id)} · ${surah.arabicTitle}';

/// R5: تسمية كارت الشبكة. لازم تكون نفس اللي بيترسم (رقم + اسم + سطر
/// المعلومات)، وإلا قارئ الشاشة بيقول حاجة والشايف بيشوف حاجة تانية.
String surahCardSemanticLabel(Surah surah) =>
    '${arabicDigits(surah.id)}\n${surah.arabicTitle}\n${surahInfoLine(surah)}';

/// R5: السطر التاني في الكارت/الصف. قبل كده كان الاسم اللاتيني («Al-Fatihah»)
/// وهو عنصر بصري مش في السيمانتكس — يعني المستخدم بيشوف لاتيني وقارئ الشاشة
/// بيقرا عربي. بقى سطر عربي واحد («مكية · ٧ آيات») وهو نفسه المقروء.
String surahInfoLine(Surah surah) => surah.infoLine(arabicDigits);

class SurahShapesSliver extends StatelessWidget {
  const SurahShapesSliver({
    super.key,
    required this.shape,
    required this.surahs,
    required this.onTap,
    required this.onLongPress,
    this.surahIconKey,
  });

  final SurahListShape shape;
  final List<Surah> surahs;
  final void Function(Surah) onTap;
  final void Function(Surah) onLongPress;
  final GlobalKey? surahIconKey;

  @override
  Widget build(BuildContext context) {
    switch (shape) {
      case SurahListShape.cards:
        return _cards(context);
      case SurahListShape.flat:
        return _flat(context);
      case SurahListShape.grid:
        return _grid(context);
      case SurahListShape.current:
        // الشكل الحالي له مساره الخاص في surahs_page.
        return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
  }

  Widget _item(BuildContext context, int index, Widget child) {
    final surah = surahs[index];
    return GestureDetector(
      // R5 (١٢ ديسمبر ٢٠٢٦): المفتاح كان على العنصر الخامس (index == 4)،
      // والقائمة lazy فالعنصر الخامس ما بيتبنيش على شاشة موبايل → مفتاح
      // الجولة ما كانش بيترسم أبدًا والجولة بتبدأ بخطوتين من ٣.
      key: index == 0 ? surahIconKey : null,
      onLongPress: () => onLongPress(surah),
      onTap: () => onTap(surah),
      behavior: HitTestBehavior.opaque,
      child: child,
    );
  }

  // 1) بطاقات هادئة
  Widget _cards(BuildContext context) {
    final palette = _palette(context);
    return SliverList.builder(
      itemCount: surahs.length,
      itemBuilder: (context, index) {
        final surah = surahs[index];
        return _item(
          context,
          index,
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
              vertical: TarteelTokens.spaceXs / 2,
            ),
            child: Container(
              height: 78,
              padding:
                  const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceMd),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
              ),
              child: Row(
                children: [
                  SurahNumberBadge(number: arabicDigits(surah.id), size: 38),
                  const SizedBox(width: TarteelTokens.spaceMd),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SurahArabicName(text: surah.arabicTitle, size: 19),
                        const SizedBox(height: 2),
                        SurahInfoLine(text: surahInfoLine(surah), size: 12),
                      ],
                    ),
                  ),
                  const SizedBox(width: TarteelTokens.spaceXs),
                  SurahFavoriteButton(surah: surah),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // 2) قائمة مسطّرة
  Widget _flat(BuildContext context) {
    final palette = _palette(context);
    return SliverList.builder(
      itemCount: surahs.length,
      itemBuilder: (context, index) {
        final surah = surahs[index];
        return _item(
          context,
          index,
          Container(
            height: 64,
            margin:
                const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceLg),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: palette.secondaryText.withValues(alpha: 0.18),
                ),
              ),
            ),
            child: Row(
              children: [
                Text(
                  arabicDigits(surah.id),
                  style: TextStyle(
                    fontFamily: TarteelTokens.headingFontFamily,
                    fontSize: 16,
                    color: palette.accent,
                  ),
                ),
                const SizedBox(width: TarteelTokens.spaceMd),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        flex: 3,
                        child:
                            SurahArabicName(text: surah.arabicTitle, size: 18),
                      ),
                      const SizedBox(width: TarteelTokens.spaceSm),
                      Flexible(
                        flex: 2,
                        child:
                            SurahInfoLine(text: surahInfoLine(surah), size: 11),
                      ),
                    ],
                  ),
                ),
                SurahFavoriteButton(surah: surah, size: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  // 3) شبكة مصغّرة
  Widget _grid(BuildContext context) {
    final palette = _palette(context);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceLg),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: TarteelTokens.spaceSm,
          crossAxisSpacing: TarteelTokens.spaceSm,
          childAspectRatio: 1.45,
        ),
        itemCount: surahs.length,
        itemBuilder: (context, index) {
          final surah = surahs[index];
          return _item(
            context,
            index,
            Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
              ),
              child: Stack(
                children: [
                  PositionedDirectional(
                    top: 2,
                    start: 2,
                    child: SurahFavoriteButton(surah: surah, size: 18),
                  ),
                  // R5-١: التسمية زي النص الظاهر بالحرف («١ · الفاتحة»)، عربي
                  // بالكامل — بدل «الفاتحة Al-Fatihah» اللي كانت بتتجمّع.
                  Semantics(
                    label: surahCardSemanticLabel(surah),
                    excludeSemantics: true,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: TarteelTokens.spaceSm),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SurahArabicName(text: surah.arabicTitle, size: 18),
                            const SizedBox(height: 6),
                            // R5: كان «١ · Al-Fatihah» — رقم عربي واسم لاتيني.
                            SurahInfoLine(text: surahInfoLine(surah), size: 10),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  TarteelPalette _palette(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? TarteelTokens.dark
          : TarteelTokens.light;
}

/// الاسم العربي: سطر واحد يتقلّص عند الطول بدل أن يُقطع.
///
/// يُستخدم في كل أشكال القائمة وفي بطاقة السورة، وعليه اختبار الاسم الطويل.
class SurahArabicName extends StatelessWidget {
  const SurahArabicName({super.key, required this.text, this.size = 19});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontFamily: TarteelTokens.headingFontFamily,
            fontSize: size,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

/// الاسم اللاتيني: ثانوي وأصغر من العربي دائمًا.
/// R5: سطر عربي واحد تحت اسم السورة، مقروء للعين ولقارئ الشاشة مع بعض.
class SurahInfoLine extends StatelessWidget {
  const SurahInfoLine({super.key, required this.text, this.size = 12});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).brightness == Brightness.dark
        ? TarteelTokens.dark
        : TarteelTokens.light;
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: size,
        color: palette.secondaryText,
      ),
    );
  }
}

class SurahLatinName extends StatelessWidget {
  const SurahLatinName({super.key, required this.text, this.size = 12});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).brightness == Brightness.dark
        ? TarteelTokens.dark
        : TarteelTokens.light;
    // R5-١ (١١ ديسمبر ٢٠٢٦): الاسم اللاتيني كان بيتجمّع في تسمية قارئ
    // الشاشة («الفاتحة Al-Fatihah») بينما النص الظاهر عربي بالكامل
    // («١ · الفاتحة»). الاسم اللاتيني بصري بس، فبيتشال من التسمية.
    return ExcludeSemantics(
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.start,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: size,
          color: palette.secondaryText,
        ),
      ),
    );
  }
}

/// نجمة الإطار مع رقم السورة في وسطها.
class SurahNumberBadge extends StatelessWidget {
  const SurahNumberBadge({super.key, required this.number, this.size = 40});

  final String number;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ColorFiltered(
            colorFilter: ColorFilter.mode(accent, BlendMode.srcIn),
            child: Image.asset("assets/images/tarteel-frame.png"),
          ),
          // الرقم بيتوسّط **بحبره** مش بصندوقه: صندوق النص فيه صعود ونزول
          // (ascent/descent)، فالتوسيط بالصندوق بيسيب الرقم مايل لتحت جوه
          // الدايرة (مقاس على ٣٩٠: الحبر تحت المركز). بنقيس حبر الرقم بـ
          // TextPainter ونزحزحه للمركز بالظبط.
          _InkCenteredText(
            text: number,
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: size * 0.36,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// نص بيتوسّط بحبره (مش بصندوقه) — لرقم جوه دايرة.
class _InkCenteredText extends StatelessWidget {
  const _InkCenteredText({required this.text, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    );
    double dy = 0;
    if (boxes.isNotEmpty) {
      final ink = boxes
          .map((box) => box.toRect())
          .reduce((a, b) => a.expandToInclude(b));
      dy = (painter.height / 2) - (ink.top + ink.height / 2);
    }
    painter.dispose();
    return Transform.translate(
      offset: Offset(0, dy),
      child: Text(text, style: style),
    );
  }
}

/// زر القلب المشترك بين الأشكال.
class SurahFavoriteButton extends StatelessWidget {
  const SurahFavoriteButton({super.key, required this.surah, this.size = 22});

  final Surah surah;
  final double size;

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final accent = Theme.of(context).colorScheme.primary;
    return ValueListenableBuilder(
      valueListenable: pageManager.favoritesNotifier,
      builder: (_, favorites, __) {
        final isFavorite = favorites.any((f) => f.id == surah.id);
        final label = isFavorite
            ? AppLocalizations.of(context).favoriteRemove
            : AppLocalizations.of(context).favoriteAdd;
        // تسمية عربية لقارئ الشاشة على زر القلب نفسه (FR-24).
        return Semantics(
          label: label,
          button: true,
          container: true,
          excludeSemantics: false,
          child: IconButton(
            tooltip: label,
            visualDensity: VisualDensity.compact,
            constraints:
                BoxConstraints.tightFor(width: size + 18, height: size + 18),
            padding: EdgeInsets.zero,
            onPressed: () async {
              final next = favorites.toList();
              if (isFavorite) {
                next.removeWhere((f) => f.id == surah.id);
              } else {
                next.add(surah);
              }
              await pageManager.changeFavorites(next);
            },
            icon: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              size: size,
              color: isFavorite ? accent : accent.withValues(alpha: 0.65),
            ),
          ),
        );
      },
    );
  }
}

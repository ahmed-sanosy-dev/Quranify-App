import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:quran_fi/components/surah_shapes.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

class SurahTile extends StatefulWidget {
  const SurahTile(
      {super.key,
      required this.surah,
      required this.onSlide,
      required this.onTap,
      required this.isChosen});

  final Surah surah;
  final void Function(BuildContext) onSlide;
  final void Function() onTap;
  final bool isChosen;

  @override
  State<SurahTile> createState() => _SurahTileState();
}

class _SurahTileState extends State<SurahTile> {
  final pageManager = getIt<PageManager>();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final headingStyle = TextStyle(
      fontFamily: TarteelTokens.headingFontFamily,
      color: colorScheme.onSurface,
      fontWeight: FontWeight.w600,
    );

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceMd,
        vertical: TarteelTokens.spaceXs,
      ),
      child: Slidable(
        startActionPane: ActionPane(
          motion: const StretchMotion(),
          children: [
            SlidableAction(
              backgroundColor: colorScheme.primary,
              autoClose: true,
              onPressed: widget.onSlide,
              icon: Icons.queue_music,
            )
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(TarteelTokens.spaceXs),
          child: ListTile(
            // الاسم العربي هو الأساس (قرار أحمد 9 ديسمبر 2026): عنوان كبير،
            // والاسم اللاتيني تحته أصغر منه، والنجمة لا تزيد عن حجم الاسم.
            leading: widget.isChosen
                ? const Icon(Icons.check)
                : SizedBox(
                    width: 34,
                    height: 34,
                    child: Stack(alignment: Alignment.center, children: [
                      ColorFiltered(
                        colorFilter: ColorFilter.mode(
                            colorScheme.primary, BlendMode.srcIn),
                        child: Image.asset("assets/images/tarteel-frame.png"),
                      ),
                      Text(
                        arabicDigits(widget.surah.id),
                        style: headingStyle.copyWith(
                          color: colorScheme.primary,
                          fontSize: 14,
                        ),
                      )
                    ]),
                  ),
            title: SurahArabicName(text: widget.surah.arabicTitle, size: 19),
            // R5-١: الاسم اللاتيني بصري بس، ما بيتحسبش في تسمية قارئ الشاشة.
            subtitle: ExcludeSemantics(
              child: Text(
                widget.surah.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? TarteelTokens.dark.secondaryText
                      : TarteelTokens.light.secondaryText,
                ),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder(
                  valueListenable: pageManager.playlistNotifier,
                  builder: (_, playlist, __) {
                    return Icon(
                      Icons.playlist_add_check,
                      color: playlist.contains(widget.surah.title)
                          ? colorScheme.primary
                          : Colors.transparent,
                    );
                  },
                ),

                // favorites icon (heart)
                ValueListenableBuilder(
                    valueListenable: pageManager.favoritesNotifier,
                    builder: (_, favorites, __) {
                      final isFavorite = favorites.contains(widget.surah);
                      // تسمية عربية لقارئ الشاشة (FR-24).
                      return IconButton(
                          tooltip: isFavorite
                              ? AppLocalizations.of(context).favoriteRemove
                              : AppLocalizations.of(context).favoriteAdd,
                          onPressed: () async {
                            final tmpFavorites = favorites;
                            if (favorites.contains(widget.surah)) {
                              tmpFavorites.removeWhere(
                                (favorite) => favorite.id == widget.surah.id,
                              );
                            } else {
                              tmpFavorites.add(widget.surah);
                            }
                            await pageManager.changeFavorites(tmpFavorites);
                          },
                          icon: Icon(
                            isFavorite ? Icons.favorite : Icons.favorite_border,
                            color: colorScheme.onPrimary,
                          ));
                    }),
              ],
            ),
            onTap: widget.onTap,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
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
            leading: widget.isChosen
                ? const Icon(Icons.check)
                : Stack(alignment: Alignment.center, children: [
                    ColorFiltered(
                      colorFilter:
                          ColorFilter.mode(colorScheme.primary, BlendMode.srcIn),
                      child: Image.asset("assets/images/tarteel-frame.png"),
                    ),
                    Text(
                      widget.surah.id.toString(),
                      style: headingStyle.copyWith(
                        color: colorScheme.primary,
                        fontSize: 20,
                      ),
                    )
                  ]),
            title: Text(
              widget.surah.title,
              style: headingStyle.copyWith(fontSize: 17),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.surah.arabicTitle,
                  style: headingStyle.copyWith(fontSize: 16),
                ),

                const SizedBox(
                  width: 20,
                ),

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
                      return IconButton(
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

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';

import '../models/surah.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

class SurahIcon extends StatefulWidget {
  const SurahIcon(
      {super.key,
      required this.surah,
      required this.isChooseMode,
      required this.isChosen});

  final Surah surah;
  final bool isChooseMode;
  final bool isChosen;

  @override
  State<SurahIcon> createState() => _SurahIconState();
}

class _SurahIconState extends State<SurahIcon> {
  final pageManager = getIt<PageManager>();
  int currentPage = 0;
  final pageController =
      PageController(initialPage: 0, keepPage: false, viewportFraction: 0.75);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
            ValueListenableBuilder(
                valueListenable: pageManager.playlistNotifier,
                builder: (_, playlist, __) {
                  final isInPlaylist = playlist.contains(widget.surah.title);
                  return ValueListenableBuilder(
                      valueListenable: pageManager.favoritesNotifier,
                      builder: (_, favorites, __) {
                        bool isFavorite = favorites.contains(widget.surah);
                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            ClipOval(
                                child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    height: 75,
                                    width: 85,
                                    decoration: BoxDecoration(
                                        color: widget.isChosen
                                            ? colorScheme.primary
                                            : currentPage == 0
                                                ? null
                                                : (currentPage == 1
                                                    ? colorScheme.primary
                                                        .withValues(alpha: 0.7)
                                                    : colorScheme.secondary),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: widget.isChooseMode
                                                ? colorScheme.primary
                                                : colorScheme.primary)),
                                    child: PageView(
                                        padEnds: true,
                                        controller: pageController,
                                        onPageChanged: (value) =>
                                            setState(() => currentPage = value),
                                        scrollDirection: Axis.vertical,
                                        children: [
                                          innerContent(),
                                          addToPlaylistWidget(widget.surah),
                                          addToFavoritesWidget(
                                              widget.surah, favorites)
                                        ]))),
                            if (isFavorite)
                              Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Icon(
                                    Icons.favorite,
                                    size: 25,
                                    color: colorScheme.primary,
                                    shadows: [
                                      Shadow(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surface,
                                          blurRadius: 10)
                                    ],
                                  )),
                            if (isInPlaylist)
                              Positioned(
                                  top: 0,
                                  right: 0,
                                  child: Icon(
                                    Icons.queue_music,
                                    size: 25,
                                    color: colorScheme.primary,
                                    shadows: [
                                      Shadow(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surface,
                                          blurRadius: 10)
                                    ],
                                  ))
                          ],
                        );
                      });
                }),
            Text(
              widget.surah.arabicTitle,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                height: 1.7,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
            Text(
              widget.surah.title,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 14,
                color: colorScheme.inversePrimary,
                height: 1.5,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            )
        ],
      ),
    );
  }

  Widget innerContent() => Center(
          child: Text(
        arabicDigits(widget.surah.id),
        style: TextStyle(
            fontFamily: TarteelTokens.headingFontFamily,
            fontSize: 20,
            color: Theme.of(context).colorScheme.primary),
      ));

  Widget addToPlaylistWidget(Surah surah) => Center(
        child: SizedBox.expand(
          child: IconButton(
            icon: const Icon(Icons.playlist_add),
            onPressed: () {
              addSurahToPlaylist(context, surah);
              setState(() {
                currentPage = 0;
              });
              pageController.jumpToPage(0);
            },
          ),
        ),
      );

  Widget addToFavoritesWidget(Surah surah, List<Surah> favorites) => Center(
        child: SizedBox.expand(
          child: IconButton(
            icon: Icon(favorites.contains(surah)
                ? Icons.favorite
                : Icons.favorite_outline),
            onPressed: () {
              if (favorites.contains(surah)) {
                favorites.remove(surah);
              } else {
                favorites.add(surah);
              }
              pageManager.changeFavorites(favorites);
              setState(() {
                currentPage = 0;
              });
              pageController.jumpToPage(0);
            },
          ),
        ),
      );
}

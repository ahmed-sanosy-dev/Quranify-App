import 'package:flutter/material.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

class RecentlyPlayedCard extends StatelessWidget {
  const RecentlyPlayedCard({super.key, required this.surah});

  final Surah surah;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 150),
      child: Card(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colorScheme.outlineVariant)),
        color: colorScheme.secondary,
        margin: const EdgeInsets.all(TarteelTokens.spaceXs),
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // الاسم العربي هو الأساس، واللاتيني تحته أصغر (قرار أحمد 9 ديسمبر 2026).
              Text(
                surah.arabicTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
              ),

              const SizedBox(
                height: 10,
              ),

              Text(
                surah.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  color: colorScheme.inversePrimary,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}

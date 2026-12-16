import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/notifiers/repeat_mode_notifer.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// أشكال بطاقة المشغّل الثلاثة الجديدة (قرار أحمد 9 ديسمبر 2026).
///
/// كل شكل يقرأ نفس حالة المشغّل الحقيقية: السورة الحالية، القارئ، التقدّم،
/// المفضلة، وتكرار التشغيل. الشكل الحالي له مساره القديم في surah_page.

TarteelPalette _palette(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? TarteelTokens.dark
        : TarteelTokens.light;

/// زر القلب للسورة التي تُشغَّل الآن.
class PlayerFavoriteButton extends StatelessWidget {
  const PlayerFavoriteButton({super.key, this.size = 22});

  final double size;

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final palette = _palette(context);
    return ValueListenableBuilder(
      valueListenable: pageManager.currentSongTitleNotifier,
      builder: (_, title, __) => ValueListenableBuilder(
        valueListenable: pageManager.favoritesNotifier,
        builder: (_, favorites, ___) {
          final isFavorite = favorites.any((f) => f.title == title);
          return Semantics(
            button: true,
            container: true,
            excludeSemantics: true,
            toggled: isFavorite,
            label: isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
            child: IconButton(
              onPressed: () async {
                final surah = pageManager.surahs
                    .firstWhere((element) => element.title == title);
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
                color: isFavorite ? palette.accent : palette.secondaryText,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// اسم السورة بالعربي مع اسم القارئ تحته.
class PlayerTitles extends StatelessWidget {
  const PlayerTitles({super.key, this.size = 26, this.center = true});

  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final palette = _palette(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        ValueListenableBuilder(
          valueListenable: pageManager.currentSurahArabicTitleNotifier,
          builder: (_, title, __) => Text(
            title,
            maxLines: 1,
            textAlign: center ? TextAlign.center : TextAlign.start,
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: size,
              fontWeight: FontWeight.w600,
              color: palette.text,
            ),
          ),
        ),
        const SizedBox(height: 4),
        ValueListenableBuilder(
          valueListenable: pageManager.currentRecitator,
          builder: (_, recitator, __) => Text(
            reciterNameAr(recitator.name),
            maxLines: 1,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              color: palette.secondaryText,
            ),
          ),
        ),
      ],
    );
  }
}

/// شريط التقدّم الحقيقي مع زمن التلاوة.
///
/// R6 (١١ ديسمبر ٢٠٢٦): لو المشغّل ما علنش المدة (على الويب مثلًا) ما ينفعش
/// الشريط يكتب ٠:٠٠/٠:٠٠ وكأن الملف فاضي. في الحالة دي بنعرض الموضع
/// المعروف وشرطة «—» مكان المدة.
class PlayerProgress extends StatelessWidget {
  const PlayerProgress({super.key});

  /// نص زمن بالعربية بصيغة س:ث أو س:ث:ث.
  static String clockLabel(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    // ١٦ ديسمبر ٢٠٢٦: كان بيطلع أرقام لاتينية والنص ده بيتعرض تحت شريط
    // التقدّم وفي «س من ص» مباشرة. كل رقم المستخدم بيعدّه عربي-هندي.
    if (hours > 0) {
      return arabicDigits(
          '$hours:${minutes.toString().padLeft(2, '0')}:$seconds');
    }
    return arabicDigits('$minutes:$seconds');
  }

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final palette = _palette(context);
    final labelStyle = TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 11,
      color: palette.secondaryText,
    );
    return ValueListenableBuilder(
      valueListenable: pageManager.progressNotifier,
      builder: (_, value, __) {
        if (value.total <= Duration.zero) {
          // مدة غير معروفة: موضع معروف + شرطة، ومفيش سحب بلا مدة.
          // مدة غير معروفة: عقدة واحدة عربية بقيمة الموضع المعروف.
          return Semantics(
            label: 'شريط التقدّم',
            value: clockLabel(value.current),
            child: ExcludeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Text(clockLabel(value.current), style: labelStyle),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LinearProgressIndicator(
                        minHeight: 3,
                        backgroundColor:
                            palette.secondaryText.withValues(alpha: 0.3),
                        color: palette.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text('—', style: labelStyle),
                  ],
                ),
              ),
            ),
          );
        }
        // R5: الشريط كان CustomPaint مش عقدة سيمانتكس، فمستخدم قارئ الشاشة
        // مش قادر يتقدّم ولا يتراجع. بقى Slider سيمانتيكي بقفزة ٥ ثواني أو
        // ١٠٪ أيهما أكبر.
        final step = value.total * 0.1 > const Duration(seconds: 5)
            ? value.total * 0.1
            : const Duration(seconds: 5);
        Duration clampTo(Duration d) => d < Duration.zero
            ? Duration.zero
            : (d > value.total ? value.total : d);
        return Semantics(
          slider: true,
          label: 'شريط التقدّم',
          value: '${clockLabel(value.current)} من ${clockLabel(value.total)}',
          increasedValue:
              '${clockLabel(clampTo(value.current + step))} من ${clockLabel(value.total)}',
          decreasedValue:
              '${clockLabel(clampTo(value.current - step))} من ${clockLabel(value.total)}',
          onIncrease: () => pageManager.seek(clampTo(value.current + step)),
          onDecrease: () => pageManager.seek(clampTo(value.current - step)),
          // ExcludeSemantics: ProgressBar جواه عقدة «Progress bar» إنجليزي على
          // نفس المستطيل، فكانت بتطلع عقدتين. عايزين عقدة slider واحدة عربي.
          child: ExcludeSemantics(
            child: ProgressBar(
              progress: value.current,
              buffered: value.buffered,
              total: value.total,
              onSeek: pageManager.seek,
              thumbColor: palette.accent,
              progressBarColor: palette.accent,
              baseBarColor: palette.secondaryText.withValues(alpha: 0.3),
              bufferedBarColor: palette.secondaryText.withValues(alpha: 0.45),
              timeLabelTextStyle: labelStyle,
              barHeight: 4,
              thumbRadius: 6,
            ),
          ),
        );
      },
    );
  }
}

/// أزرار النقل والتشغيل. نص الحالة بتباين عالٍ في الوضعين.
class PlayerTransport extends StatelessWidget {
  const PlayerTransport({
    super.key,
    this.playSize = 64,
    this.sideSize = 34,
    this.showStatus = true,
  });

  final double playSize;
  final double sideSize;
  final bool showStatus;

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final palette = _palette(context);
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder(
      valueListenable: pageManager.playButtonNotifier,
      builder: (_, state, __) {
        final label = switch (state) {
          ButtonState.loading => l10n.statusLoading,
          ButtonState.playing => l10n.statusPlaying,
          ButtonState.paused => l10n.statusPaused,
        };
        final IconData icon = switch (state) {
          ButtonState.loading => Icons.hourglass_top,
          ButtonState.playing => Icons.pause_rounded,
          ButtonState.paused => Icons.play_arrow_rounded,
        };
        void onPressed() {
          if (state == ButtonState.playing) {
            pageManager.pause();
          } else {
            pageManager.play();
          }
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showStatus) ...[
              // R5: كلمة الحالة خارج شجرة الإتاحة — الفعل على زرار
              // التشغيل («إيقاف مؤقت»/«تشغيل») هو اللي بيتقري.
              ExcludeSemantics(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: palette.text.withValues(alpha: 0.85),
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: pageManager.isSwitchingTrack,
                  builder: (_, switching, __) => Semantics(
                    button: true,
                    container: true,
                    excludeSemantics: true,
                    label: 'السورة السابقة',
                    enabled: !switching,
                    child: IconButton(
                      tooltip: 'السورة السابقة',
                      onPressed: switching ? null : pageManager.previous,
                      iconSize: sideSize,
                      color: palette.text,
                      icon: switching
                          ? SizedBox(
                              width: sideSize * 0.8,
                              height: sideSize * 0.8,
                              child: const CircularProgressIndicator(
                                strokeWidth: 3,
                              ),
                            )
                          : const Icon(Icons.skip_previous_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: TarteelTokens.spaceMd),
                Semantics(
                  button: true,
                  container: true,
                  excludeSemantics: true,
                  // R5: التسمية لازم تقول الفعل («إيقاف مؤقت»/«تشغيل») مش
                  // كلمة الحالة («شغّال»)، وإلا قارئ الشاشة بيقول جملة بلا فعل.
                  label: state == ButtonState.playing ? 'إيقاف مؤقت' : 'تشغيل',
                  enabled: state != ButtonState.loading,
                  child: SizedBox(
                    width: playSize,
                    height: playSize,
                    child: Material(
                      shape: const CircleBorder(),
                      color: palette.accent,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onPressed,
                        child: Icon(icon,
                            size: playSize * 0.5, color: palette.background),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: TarteelTokens.spaceMd),
                ValueListenableBuilder<bool>(
                  valueListenable: pageManager.isSwitchingTrack,
                  builder: (_, switching, __) => Semantics(
                    button: true,
                    container: true,
                    excludeSemantics: true,
                    label: 'السورة التالية',
                    enabled: !switching,
                    child: IconButton(
                      tooltip: 'السورة التالية',
                      onPressed: switching ? null : pageManager.next,
                      iconSize: sideSize,
                      color: palette.text,
                      icon: switching
                          ? SizedBox(
                              width: sideSize * 0.8,
                              height: sideSize * 0.8,
                              child: const CircularProgressIndicator(
                                strokeWidth: 3,
                              ),
                            )
                          : const Icon(Icons.skip_next_rounded),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// أزرار ثانوية: خلط، تكرار، مؤقّت النوم، والقلب.
class PlayerSecondaryRow extends StatelessWidget {
  const PlayerSecondaryRow({super.key, this.showFavorite = true});

  final bool showFavorite;

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final palette = _palette(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ValueListenableBuilder(
          valueListenable: pageManager.isShuffleModeEnabledNotifier,
          builder: (_, enabled, __) => Semantics(
            button: true,
            container: true,
            excludeSemantics: true,
            label: 'خلط عشوائي',
            toggled: enabled,
            child: IconButton(
              onPressed: pageManager.shuffle,
              icon: Icon(Icons.shuffle_rounded,
                  size: 20,
                  color: enabled ? palette.accent : palette.secondaryText),
            ),
          ),
        ),
        const SizedBox(width: TarteelTokens.spaceMd),
        ValueListenableBuilder(
          valueListenable: pageManager.repeatModeNotifier,
          builder: (_, mode, __) => Semantics(
            button: true,
            container: true,
            excludeSemantics: true,
            label: 'تكرار',
            value: switch (mode) {
              RepeatModeState.none => 'مقفول',
              RepeatModeState.all => 'السورة كلها',
              RepeatModeState.one => 'السورة مرة واحدة',
            },
            child: IconButton(
              onPressed: pageManager.repeat,
              icon: Icon(
                switch (mode) {
                  RepeatModeState.none => Icons.repeat_rounded,
                  RepeatModeState.all => Icons.repeat_on_rounded,
                  RepeatModeState.one => Icons.repeat_one_on_rounded,
                },
                size: 20,
                color: mode == RepeatModeState.none
                    ? palette.secondaryText
                    : palette.accent,
              ),
            ),
          ),
        ),
        const SizedBox(width: TarteelTokens.spaceMd),
        if (showFavorite) PlayerFavoriteButton(size: 20),
      ],
    );
  }
}

/// ١) غلاف كامل: صورة الغلاف تملأ الشاشة والنصوص فوقها.
class FullCoverPlayer extends StatelessWidget {
  const FullCoverPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: palette.background),
        // الغلاف بعرض الشاشة وأعلى الصفحة، ويتلاشى طرفه السفلي في الخلفية
        // بدل أن يُكبَّر فيفقد جودته أو يترك حدًّا حادًّا.
        Align(
          alignment: Alignment.topCenter,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.white, Colors.transparent],
              stops: [0.0, 0.72, 1.0],
            ).createShader(rect),
            child: Image.asset(
              'assets/images/quran.jpg',
              fit: BoxFit.fitWidth,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.background.withValues(alpha: 0.05),
                palette.background.withValues(alpha: 0.85),
                palette.background,
              ],
              stops: const [0.0, 0.55, 0.8],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceLg, 0, TarteelTokens.spaceLg, 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PlayerTitles(),
                const SizedBox(height: TarteelTokens.spaceLg),
                const PlayerProgress(),
                const SizedBox(height: TarteelTokens.spaceSm),
                const PlayerTransport(),
                const SizedBox(height: TarteelTokens.spaceSm),
                const PlayerSecondaryRow(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// ٢) بطاقة عائمة: بطاقة في وسط الشاشة على تدرّج هادئ.
class FloatingCardPlayer extends StatelessWidget {
  const FloatingCardPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = _palette(context);
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.4),
          radius: 1.1,
          colors: [palette.surface, palette.background],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Container(
            padding: const EdgeInsets.all(TarteelTokens.spaceLg),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(TarteelTokens.radiusLg),
              boxShadow: [
                BoxShadow(
                  color: Colors.black
                      .withValues(alpha: TarteelTokens.shadowOpacity + 0.04),
                  blurRadius: TarteelTokens.shadowBlur * 2,
                  offset: TarteelTokens.shadowOffset,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
                  child: Image.asset('assets/images/quran.jpg',
                      height: 200, width: 200, fit: BoxFit.cover),
                ),
                const SizedBox(height: TarteelTokens.spaceLg),
                const PlayerTitles(size: 22),
                const SizedBox(height: TarteelTokens.spaceMd),
                const PlayerProgress(),
                const SizedBox(height: TarteelTokens.spaceSm),
                const PlayerTransport(playSize: 58, sideSize: 30),
                const SizedBox(height: TarteelTokens.spaceXs),
                const PlayerSecondaryRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ٣) بسيط مفتوح: غلاف صغير وأزرار دائرية على خلفية الشاشة.
class MinimalPlayer extends StatelessWidget {
  const MinimalPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceLg),
      child: Column(
        children: [
          const Spacer(),
          ClipRRect(
            borderRadius: BorderRadius.circular(TarteelTokens.radiusLg),
            child: Image.asset('assets/images/quran.jpg',
                height: 240, width: 240, fit: BoxFit.cover),
          ),
          const SizedBox(height: TarteelTokens.spaceXl),
          const PlayerTitles(size: 28),
          const Spacer(),
          const PlayerProgress(),
          const SizedBox(height: TarteelTokens.spaceLg),
          const PlayerTransport(),
          const SizedBox(height: TarteelTokens.spaceSm),
          PlayerSecondaryRow(showFavorite: true),
          const SizedBox(height: TarteelTokens.spaceMd),
        ],
      ),
    );
  }
}

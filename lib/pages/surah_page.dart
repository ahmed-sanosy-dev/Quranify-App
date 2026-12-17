import 'dart:async';
import 'dart:ui';

import 'package:animated_background/animated_background.dart';
import 'package:audio_service/audio_service.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/neu_box.dart';
import 'package:quran_fi/components/connection_stalled_notice.dart';
import 'package:quran_fi/components/player_shapes.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/components/playback_speed_sheet.dart';
import 'package:quran_fi/components/sleep_timer_dialog.dart';
import 'package:quran_fi/components/sound_icon.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/notifiers/repeat_mode_notifer.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/services/deferred_audio_handler.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

import '../services/service_locator.dart';

class SurahPage extends StatefulWidget {
  const SurahPage({super.key});

  @override
  State<SurahPage> createState() => _SurahPageState();
}

class _SurahPageState extends State<SurahPage> with TickerProviderStateMixin {
  final pageManager = getIt<PageManager>();

  // conver duration into min:sec
  String formatTime(Duration duration) {
    String twoDigitSeconds =
        duration.inSeconds.remainder(60).toString().padLeft(2, "0");
    return "${duration.inMinutes}:$twoDigitSeconds";
  }

  void removeSurahFromPlaylist(Surah surah) {
    pageManager.remove(surah);
  }

  void playSurah(Surah surah) {
    final pageManager = getIt<PageManager>();
    pageManager.playSurah(surah);
  }

  void _handlePlaybackSpeed(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) => const PlaybackSpeedSheet(),
    );
  }

  void _handleSleepTimer(context) {
    showDialog(
      context: context,
      builder: (context) => const SleepTimerDialog(),
    );
  }

  void showMenu(BuildContext context) {
    final pageManager = getIt<PageManager>();

    showModalBottomSheet(
      context: context,
      builder: (context) => SingleChildScrollView(
        child: ValueListenableBuilder(
            valueListenable: pageManager.currentRecitator,
            builder: (_, currentRecitator, __) {
              return RadioGroup<int>(
                groupValue: currentRecitator.id,
                onChanged: (id) async {
                  if (id != null) {
                    await pageManager.changeRecitator(id);

                    pageManager.pause();
                    pageManager.play();
                    if (context.mounted) Navigator.pop(context);
                  }
                },
                child: Column(
                  children: List.generate(
                    pageManager.recitators.length,
                    (index) {
                      final recitator = pageManager.recitators[index];
                      return RadioListTile(
                          title: Text(
                            reciterNameAr(recitator.name),
                          ),
                          // R2: كان بيعرض «Mujawwad/Murattal» لاتيني في واجهة عربية.
                          subtitle: recitator.style != null
                              ? Text(
                                  recitator.style == 'Murattal'
                                      ? 'مرتّل'
                                      : 'مجوّد',
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .inversePrimary,
                                      fontSize: 12))
                              : null,
                          value: recitator.id);
                    },
                  ),
                ),
              );
            }),
      ),
    );
  }

  void showPlaylist(BuildContext context) {
    showModalBottomSheet(
        context: context, builder: (context) => playlistWidget());
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // R5 (١٢ ديسمبر ٢٠٢٦): الغلاف ده بيعمل عقدة إتاحة بتغطي الشاشة كلها
      // (bounds = الشاشة، clickable) — أي ضغطة ممكن تروح لها بدل الزرار اللي
      // تحتها. وظيفته سحب لتحت للإغلاق، وفيه زر «رجوع» مسمّى، فبنستثنيه.
      excludeFromSemantics: true,
      onPanUpdate: (details) {
        if (details.delta.dy > 5) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
              tooltip: 'رجوع',
              onPressed: Navigator.of(context).pop,
              icon: const Icon(Icons.keyboard_arrow_down)),
          backgroundColor: Colors.transparent,
          bottomOpacity: 0,
          elevation: 0,
          actions: [
            _DownloadAction(pageManager: pageManager),
            IconButton(
                tooltip: 'قائمة التشغيل',
                onPressed: (() => showPlaylist(context)),
                icon: const Icon(Icons.queue_music)),
            IconButton(
                tooltip: 'القارئ',
                onPressed: () => showMenu(context),
                icon: const Icon(Icons.person)),
            IconButton(
                tooltip: 'سرعة التلاوة',
                onPressed: () => _handlePlaybackSpeed(context),
                icon: const Icon(Icons.speed)),
            IconButton(
                tooltip: 'مؤقت النوم',
                onPressed: () => _handleSleepTimer(context),
                icon: ValueListenableBuilder(
                  valueListenable: pageManager.sleepTimer,
                  builder: (_, time, __) {
                    if (time <= 0) {
                      return const Icon(Icons.timer);
                    } else {
                      return Text(time.toString());
                    }
                  },
                ))
          ],
        ),
        body: ValueListenableBuilder(
            valueListenable: pageManager.playButtonNotifier,
            builder: (_, value, __) {
              // الأشكال الجديدة تقرأ على خلفية أهدأ: تمويه أخف وحجاب أقوى حتى
              // يبقى اسم السورة واضحًا، خصوصًا في الوضع النهاري.
              final bool plainShape =
                  context.watch<ViewShapeProvider>().playerShape !=
                      PlayerShape.current;
              return AnimatedBackground(
                behaviour: RandomParticleBehaviour(
                  options: ParticleOptions(
                      spawnMaxRadius: 50,
                      spawnMinSpeed: value == ButtonState.paused ||
                              value == ButtonState.loading
                          ? 0
                          : 25,
                      particleCount: plainShape ? 24 : 60,
                      spawnMaxSpeed: value == ButtonState.loading ||
                              value == ButtonState.paused
                          ? 0
                          : 50,
                      minOpacity: plainShape ? 0.04 : 0.1,
                      maxOpacity: plainShape ? 0.35 : 1,
                      opacityChangeRate: 0.25,
                      spawnOpacity: 0,
                      baseColor: Theme.of(context).colorScheme.primary),
                ),
                vsync: this,
                child: BackdropFilter(
                    filter: ImageFilter.blur(
                        sigmaX: plainShape ? 6 : 15,
                        sigmaY: plainShape ? 6 : 15),
                    child: Container(
                      color: Theme.of(context)
                          .colorScheme
                          .surface
                          .withValues(alpha: plainShape ? 0.62 : 0.1),
                      child: playerBody(),
                    )),
              );
            }),
      ),
    );
  }

  Widget playlistWidget() => Stack(
        children: [
          ReorderableListView.builder(
            padding: const EdgeInsets.only(bottom: 75),
            itemCount: pageManager.playlist.length,
            itemBuilder: (context, index) {
              final MediaItem surah = pageManager.playlist[index];
              // R6: التظليل كان بيقرأ من عنوان الأغنية، والعنوان بيتغيّر قبل
              // الفهرس أحيانًا فيفضل الصف الأول هو المتظلّل دايمًا. بقى
              // بيقرأ من نفس مصدر الحالة اللي المشغّل بيستخدمه: معرّف المقطع.
              final bool isPlaying =
                  pageManager.currentMediaIdNotifier.value == surah.id;

              return ListTile(
                key: Key(surah.id),
                iconColor:
                    isPlaying ? Theme.of(context).colorScheme.onPrimary : null,
                leading: const Icon(Icons.drag_handle),
                // R6: كان «Al-Fatihah» فوق و«الفاتحة» تحت. نص عربي واحد.
                title: Text(
                  surah.extras?["arabicTitle"] as String? ?? surah.title,
                  style:
                      const TextStyle(fontFamily: TarteelTokens.bodyFontFamily),
                ),
                onTap: () {
                  playSurah(Surah.fromMediaItem(surah));
                  Navigator.pop(context);
                },
                trailing: IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  onPressed: () =>
                      removeSurahFromPlaylist(Surah.fromMediaItem(surah)),
                ),
              );
            },
            onReorderItem: (oldIndex, newIndex) {
              pageManager.move(oldIndex, newIndex);
            },
          ),

          // Deleta all Surahs from playlist button
          Positioned(
            bottom: 20,
            right: 20,
            child: ElevatedButton(
              onPressed: () async {
                await pageManager.removeAll();
                if (context.mounted) {
                  Navigator.popUntil(
                    // ignore: use_build_context_synchronously
                    context,
                    (route) => route.isFirst,
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  foregroundColor: Theme.of(context).colorScheme.onError),
              child: Row(
                children: [
                  const Icon(Icons.delete),
                  SizedBox(width: 10),
                  Text(AppLocalizations.of(context).deleteAll),
                ],
              ),
            ),
          )
        ],
      );

  /// جسم المشغّل حسب الشكل المختار في الإعدادات (قرار أحمد 9 ديسمبر 2026).
  Widget playerBody() {
    final shape = context.watch<ViewShapeProvider>().playerShape;
    return switch (shape) {
      PlayerShape.current => surahPage(),
      PlayerShape.fullCover => const FullCoverPlayer(),
      PlayerShape.floating => const FloatingCardPlayer(),
      PlayerShape.minimal => const MinimalPlayer(),
    };
  }

  Widget surahPage() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(left: 25, right: 25),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // album network
              NeuBox(
                  child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  children: [
                    // image
                    ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset("assets/images/quran.jpg")),

                    Padding(
                      padding: const EdgeInsets.all(15),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // heart Icon

                          ValueListenableBuilder(
                            valueListenable: pageManager.favoritesNotifier,
                            builder: (__, favorites, _) {
                              return ValueListenableBuilder(
                                  valueListenable:
                                      pageManager.currentSongTitleNotifier,
                                  builder: (__, surahTitle, _) {
                                    bool isFavorite = false;

                                    for (var surah in favorites) {
                                      if (surah.title == surahTitle) {
                                        isFavorite = true;
                                      }
                                    }

                                    IconData iconData = isFavorite
                                        ? Icons.favorite
                                        : Icons.favorite_border;

                                    // R5: كان زرار بدون تسمية في الشكل الحالي.
                                    return IconButton(
                                        tooltip: isFavorite
                                            ? 'إزالة من المفضلة'
                                            : 'إضافة إلى المفضلة',
                                        onPressed: () {
                                          final surah =
                                              pageManager.surahs.firstWhere(
                                            (element) =>
                                                element.title == surahTitle,
                                          );
                                          if (isFavorite) {
                                            favorites.remove(surah);
                                          } else {
                                            favorites.add(surah);
                                          }
                                          pageManager
                                              .changeFavorites(favorites);
                                          setState(
                                            () {},
                                          );
                                        },
                                        icon: Icon(iconData));
                                  });
                            },
                          ),

                          // surah and recitator name
                          // ١٧ ديسمبر ٢٠٢٦: الصف كان بيفيض ١٨px عند ٣٩٠dp
                          // لما يبقى فيه اسم سورة حقيقي (النساء) + اسم القارئ.
                          // العمود بقى مرن وبيلف بدل ما يدفع القلب بره الصف.
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ValueListenableBuilder(
                                    valueListenable: pageManager
                                        .currentSurahArabicTitleNotifier,
                                    builder: (_, surah, __) {
                                      return Text(
                                        surah,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 20),
                                      );
                                    }),
                                ValueListenableBuilder(
                                    valueListenable:
                                        pageManager.currentRecitator,
                                    builder: (_, recitator, __) =>
                                        Text(reciterNameAr(recitator.name))),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  ],
                ),
              )),

              const SizedBox(
                height: 25,
              ),

              Column(
                children: [
                  const SoundIcon(),

                  const SizedBox(
                    height: 15,
                  ),

                  // song duration progress
                  ValueListenableBuilder(
                      valueListenable: pageManager.progressNotifier,
                      builder: (_, value, __) {
                        //print("total: ${value.total}");
                        //print("Position: ${value.current}");
                        // R5: عقدة slider واحدة بقيمة، زي باقي الأشكال.
                        final step =
                            value.total * 0.1 > const Duration(seconds: 5)
                                ? value.total * 0.1
                                : const Duration(seconds: 5);
                        Duration clampTo(Duration d) => d < Duration.zero
                            ? Duration.zero
                            : (d > value.total ? value.total : d);
                        // ١٧ ديسمبر ٢٠٢٦: كان بيكتب «0:00» بأرقام لاتينية على
                        // شاشة عربية بالكامل. المصدر الواحد للنص الزمني هو
                        // `PlayerProgress.clockLabel` (عربي-هندي) — مش نسخة تانية.
                        String clock(Duration d) =>
                            PlayerProgress.clockLabel(d);
                        return Semantics(
                            slider: true,
                            label: 'شريط التقدّم',
                            value: value.total > Duration.zero
                                ? '${clock(value.current)} من ${clock(value.total)}'
                                : clock(value.current),
                            increasedValue:
                                clock(clampTo(value.current + step)),
                            decreasedValue:
                                clock(clampTo(value.current - step)),
                            onIncrease: () =>
                                pageManager.seek(clampTo(value.current + step)),
                            onDecrease: () =>
                                pageManager.seek(clampTo(value.current - step)),
                            child: ExcludeSemantics(
                                // ١٧ ديسمبر ٢٠٢٦: الباكدج بيرسم «0:00» بأرقام
                                // لاتينية ومفيش عنده خطّاف لتغيير النص
                                // (`timeLabelBuilder` مش موجود في 2.0.3).
                                // فأرقامه بتتقفل، والسطر بيتكتب عندنا بـ
                                // `PlayerProgress.clockLabel` العربي-هندي.
                                child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    SizedBox(
                                        width: 64,
                                        child: Text(clock(value.current),
                                            style: TextStyle(
                                              fontFamily:
                                                  TarteelTokens.bodyFontFamily,
                                              fontSize: 11,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.7),
                                            ))),
                                    SizedBox(
                                        width: 64,
                                        child: Text(clock(value.total),
                                            style: TextStyle(
                                              fontFamily:
                                                  TarteelTokens.bodyFontFamily,
                                              fontSize: 11,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withValues(alpha: 0.7),
                                            ))),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                // ١٧ ديسمبر ٢٠٢٦: «الاتصال واقف» — سطر في
                                // تخطيط المشغّل، مش فوق المحتوى، والصوت ما
                                // بيتوقفش.
                                ValueListenableBuilder<bool>(
                                  valueListenable:
                                      pageManager.stalledNotifier,
                                  builder: (context, stalled, _) =>
                                      ConnectionStalledNotice(
                                    visible: stalled,
                                    onRetry: pageManager.play,
                                  ),
                                ),
                                ProgressBar(
                                  timeLabelLocation: TimeLabelLocation.none,
                                  // الباكدج **بيرسم** نصوص الأوقات بالـCanvas
                                  // دايمًا؛ `none` بيقلّل الارتفاع بس، فالنص
                                  // بيتقص ويطلع «...». فبيتقفل بالشفافية.
                                  timeLabelTextStyle: const TextStyle(
                                      color: Colors.transparent),
                                  thumbColor:
                                      Theme.of(context).colorScheme.onPrimary,
                                  progressBarColor:
                                      Theme.of(context).colorScheme.onPrimary,
                                  progress: value.current,
                                  buffered: value.buffered,
                                  total: value.total,
                                  onSeek: pageManager.seek,
                                ),
                              ],
                            )));
                      }),
                ],
              ),

              const SizedBox(
                height: 25,
              ),

              // حالة التشغيل: سطر مستقل فوق الأزرار، مش جوه عمود زر التشغيل.
              ValueListenableBuilder(
                  valueListenable: pageManager.playButtonNotifier,
                  builder: (_, value, __) {
                    final l10n = AppLocalizations.of(context);
                    final label = switch (value) {
                      ButtonState.loading => l10n.statusLoading,
                      ButtonState.playing => l10n.statusPlaying,
                      ButtonState.paused => l10n.statusPaused,
                    };
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ExcludeSemantics(
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                    );
                  }),

              // playback controls
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // shuffle icon
                  ValueListenableBuilder(
                      valueListenable: pageManager.isShuffleModeEnabledNotifier,
                      builder: (_, isShuffleModeEnabled, __) {
                        return IconButton(
                          // R5: توحيد الاسم مع باقي الأشكال.
                          tooltip: 'خلط عشوائي',
                          icon: Icon(
                            Icons.shuffle,
                            color: isShuffleModeEnabled
                                ? Theme.of(context).colorScheme.onPrimary
                                : null,
                          ),
                          onPressed: pageManager.shuffle,
                        );
                      }),

                  // skip previous
                  // R5 (١٢ ديسمبر ٢٠٢٦): الفعل على العقدة نفسها مش على
                  // GestureDetector الداخلي. ١٧ ديسمبر: هدف ٤٨×٤٨.
                  _playerControl(
                    label: 'السورة السابقة',
                    onTap: pageManager.previous,
                    icon: Icons.skip_previous,
                  ),

                  // play pause
                  ValueListenableBuilder(
                      valueListenable: pageManager.playButtonNotifier,
                      builder: (_, value, __) {
                        // ١٧ ديسمبر ٢٠٢٦: كلمة الحالة كانت جوه عمود زر
                        // التشغيل، فبتزقّه ١٦dp تحت زراير السابق/التالي —
                        // صف أزرار بزرار نازل. بقت سطر مستقل فوق الصف،
                        // والأزرار الخمسة على خط واحد.
                        return playPauseButton(value);
                      }),

                  // skip forward
                  _playerControl(
                    label: 'السورة التالية',
                    onTap: pageManager.next,
                    icon: Icons.skip_next,
                  ),

                  // repeat icon
                  ValueListenableBuilder(
                    valueListenable: pageManager.repeatModeNotifier,
                    builder: (_, repeatMode, __) {
                      IconData iconData;
                      Color? iconColor;
                      switch (repeatMode) {
                        case RepeatModeState.none:
                          iconData = Icons.repeat;
                          break;
                        case RepeatModeState.all:
                          iconData = Icons.repeat_outlined;
                          iconColor = Theme.of(context).colorScheme.onPrimary;
                          break;

                        case RepeatModeState.one:
                          iconData = Icons.repeat_one_outlined;
                          iconColor = Theme.of(context).colorScheme.onPrimary;
                          break;
                      }

                      return IconButton(
                          tooltip: 'تكرار',
                          onPressed: pageManager.repeat,
                          icon: Icon(
                            iconData,
                            color: iconColor,
                          ));
                    },
                  )
                ],
              ),

              const SizedBox(
                height: 25,
              )
            ],
          ),
        ),
      );

  /// زر التشغيل/الإيقاف حسب حالة المشغّل (FR-19).
  /// زر تحكّم في المشغّل: هدف لمس ٤٨×٤٨ وعقدة سيمانتكس واحدة باسمه.
  ///
  /// ١٧ ديسمبر ٢٠٢٦: تدقيق الإتاحة طلع ٣ عناصر ٢٤×٢٤ (السابق · التالي ·
  /// التشغيل) وواحد منهم **من غير اسم** — عنصر بيتداس ومش مقروء لقارئ
  /// الشاشة. السبب إن الأيقونة كانت هي حجم العقدة، والـ`IconButton` جوه صف
  /// مضغوط اتصغّر. القياس في `a11y_player_mushaf_audit_test`.
  Widget _playerControl({
    required String label,
    required VoidCallback onTap,
    required IconData icon,
  }) =>
      Semantics(
        button: true,
        container: true,
        excludeSemantics: true,
        label: label,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onTap,
            child: Center(child: Icon(icon)),
          ),
        ),
      );

  Widget playPauseButton(ButtonState value) {
    switch (value) {
      case ButtonState.loading:
        return const Center(child: CircularProgressIndicator());
      case ButtonState.paused:
        return _playerControl(
            label: 'تشغيل', onTap: pageManager.play, icon: Icons.play_arrow);
      case ButtonState.playing:
        return _playerControl(
            label: 'إيقاف مؤقت', onTap: pageManager.pause, icon: Icons.pause);
    }
  }
}

/// زر تنزيل السورة اللي بتتسمع دلوقتي (ت٣).
///
/// قبل كده مفيش أي مكان في التطبيق بيطلب تنزيل، فشاشة التنزيلات كانت تفضل
/// فاضية على طول. الزر ده بيوضّح الحالة: مش منزّلة، جاري التنزيل، أو منزّلة.
class _DownloadAction extends StatefulWidget {
  const _DownloadAction({required this.pageManager});

  final PageManager pageManager;

  @override
  State<_DownloadAction> createState() => _DownloadActionState();
}

class _DownloadActionState extends State<_DownloadAction> {
  /// آخر سبب اتطبع. اللوج بيتنادى من initState / didChangeDependencies /
  /// مستمع mediaItem — مش من build()، ومرة واحدة لكل سبب.
  String? _loggedReason;

  /// بصمة آخر حقن تشخيص اتعرض (عشان ما يتكررش مع كل rebuild).
  String? _diagSignature;

  /// حقيقة «منزّلة» من القرص، بمفتاح (سورة:قارئ).
  StreamSubscription<MediaItem?>? _mediaSub;
  DownloadManager? _manager;

  @override
  void initState() {
    super.initState();
    if (getIt.isRegistered<AudioHandler>()) {
      _mediaSub =
          getIt<AudioHandler>().mediaItem.listen((_) => _logHiddenReason());
    }
    // R2: أي تغيير في مدير التنزيل (مهمة خلصت مثلًا) بيعيد قراءة حقيقة القرص.
    _manager =
        getIt.isRegistered<DownloadManager>() ? getIt<DownloadManager>() : null;
    _manager?.addListener(_onDownloadsChanged);
    _logHiddenReason();
  }

  void _onDownloadsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _logHiddenReason();
  }

  @override
  void dispose() {
    _mediaSub?.cancel();
    _manager?.removeListener(_onDownloadsChanged);
    super.dispose();
  }

  /// سبب اختفاء الزر — بره build()، عشان ما يطبعش مع كل rebuild.
  void _logHiddenReason() {
    final String? reason;
    if (!getIt.isRegistered<DownloadManager>()) {
      reason = '[download] الزر مخفي: DownloadManager مش مسجّل';
    } else if (!getIt<DownloadManager>().isSupported) {
      reason = '[download] الزر مخفي: isSupported=false '
          '(platform=${defaultTargetPlatform.name})';
    } else if (widget.pageManager.currentSurahId == null) {
      reason = '[download] الزر مخفي: مفيش سورة حالية';
    } else {
      reason = null;
    }
    if (reason != null && reason != _loggedReason) {
      _loggedReason = reason;
    }
    // تشخيص (١٢ ديسمبر ٢٠٢٦): mediaItem نفسه null، ولا موجود و`id` مش رقم؟
    if (reason != null) _logDiagnostics();
  }

  /// حقن `[dl-diag]` — بيتنادى مع سبب الاختفاء بس، ومرة لكل تغيّر في الحالة.
  void _logDiagnostics() {
    final handler =
        getIt.isRegistered<AudioHandler>() ? getIt<AudioHandler>() : null;
    final mediaItem = handler?.mediaItem.value;
    final queue = handler?.queue.value ?? const <MediaItem>[];
    final pageManager = widget.pageManager;
    final deferred = handler is DeferredAudioHandler ? handler : null;
    final signature = [
      mediaItem?.id,
      mediaItem?.title,
      queue.length,
      pageManager.currentSurahId,
      pageManager.currentSongTitleNotifier.value,
      deferred?.debugCurrentIndex,
    ].join('|');
    if (signature == _diagSignature) return;
    _diagSignature = signature;
  }

  @override
  Widget build(BuildContext context) {
    if (!getIt.isRegistered<DownloadManager>()) {
      return const SizedBox.shrink();
    }
    final manager = getIt<DownloadManager>();
    final pageManager = widget.pageManager;
    final l10n = AppLocalizations.of(context);
    // R2 (١٢ ديسمبر ٢٠٢٦): الزر كان بيتبني مرة واحدة وقت فتح الشاشة — وساعتها
    // مفيش سورة شغالة، فـ`currentSurahId` كان null والزر بيفضل مخفي بعد ما
    // التلاوة تبدأ (مفيش setState ولا مستمع بيوقّظه). بنسمع نفس المصدر اللي
    // العنوان بيسمعه (`currentMediaIdNotifier`)، فأول ما المقطع يتحدّد الزر
    // بيترسم في نفس التحديث.
    return ValueListenableBuilder<String>(
      valueListenable: pageManager.currentMediaIdNotifier,
      builder: (context, _, __) => ValueListenableBuilder<Recitator>(
        // R2: حالة التنزيل مربوطة بالقارئ كمان. من غير ده، تغيير القارئ
        // كان بيسيب الزر على حالة القارئ القديم لحد rebuild تاني.
        valueListenable: pageManager.currentRecitator,
        builder: (context, __, ___) => AnimatedBuilder(
          animation: manager,
          builder: (context, _) {
            if (!manager.isSupported) {
              return const SizedBox.shrink();
            }
            final surahId = pageManager.currentSurahId;
            if (surahId == null) {
              return const SizedBox.shrink();
            }
            final reciterId = pageManager.currentRecitator.value.id;
            final task = manager.tasks
                .where((t) => t.surahId == surahId && t.reciterId == reciterId)
                .firstOrNull;

            // R2: «منزّلة» حقيقة على القرص — من حالة المدير المتزامنة.
            // الترتيب: ملف موجود → «التنزيلات» · مهمة جارية → سبينر ·
            // مفيش → «تنزيل السورة».
            if (manager.isDownloadedSync(surahId, reciterId)) {
              return IconButton(
                tooltip: l10n.downloads,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DownloadsPage()),
                ),
                icon: Icon(Icons.download_done,
                    color: Theme.of(context).colorScheme.primary),
              );
            }
            if (task != null &&
                (task.status == DownloadStatus.running ||
                    task.status == DownloadStatus.queued)) {
              final fraction = task.fraction;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      value: fraction,
                      strokeWidth: 2.5,
                    ),
                  ),
                ),
              );
            }
            return IconButton(
              tooltip: l10n.downloadSurah,
              onPressed: () async {
                await manager.enqueue(surahId: surahId, reciterId: reciterId);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(l10n
                      .downloadStarted(pageManager.currentSurahArabicTitle)),
                ));
              },
              icon: const Icon(Icons.download_for_offline_outlined),
            );
          },
        ),
      ),
    );
  }
}

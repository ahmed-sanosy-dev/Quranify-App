import 'package:flutter/material.dart';
import 'package:quran_fi/components/neu_box.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/pages/surah_page.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شريط المشغّل الصغير اللي بيظهر تحت أي شاشة لما فيه تلاوة شغالة.
///
/// R2 (١٢ ديسمبر ٢٠٢٦): شاشة المصحف ما كانش فيها أي تحكم صوت — المستخدم
/// بيدخل يقرأ والتلاوة شغالة في الخلفية وما يقدرش يوقفها. الشريط ده هو نفسه
/// اللي في الرئيسية، فالتجربة متسقة.
class MiniPlayerBar extends StatelessWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    // بعض الشاشات بتتفتح في اختبارات بدون تسجيل PageManager؛ الشريط ما
    // يبقاش سبب انهيار، يختفي بس.
    if (!getIt.isRegistered<PageManager>()) return const SizedBox.shrink();
    final pageManager = getIt<PageManager>();
    return ValueListenableBuilder<String>(
      valueListenable: pageManager.currentSongTitleNotifier,
      builder: (_, surah, __) {
        if (surah == "") return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 5),
          child: const LittleAudioPlayer(),
        );
      },
    );
  }
}

class LittleAudioPlayer extends StatefulWidget {
  const LittleAudioPlayer({super.key});

  @override
  State<LittleAudioPlayer> createState() => _MyWidgetState();
}

class _MyWidgetState extends State<LittleAudioPlayer> {
  bool _hasSwiped = false;

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();

    return GestureDetector(
      // R2 (١٢ ديسمبر ٢٠٢٦): الغلاف ده كان بيعمل عقدة واحدة قابلة للضغط
      // بتمتص زر التشغيل/الإيقاف جواها — قارئ الشاشة كان يسمع اسم السورة
      // ويدوس من غير ما يعرف إذا هيفتح المشغّل ولا هيوقف التلاوة.
      excludeFromSemantics: true,
      onPanStart: (details) => _hasSwiped = false,
      onPanUpdate: (details) {
        if (!_hasSwiped) {
          if (details.delta.dx > 5) {
            pageManager.previous();
          } else if (details.delta.dx < -5) {
            pageManager.next();
          }
          _hasSwiped = true;
        }
      },
      onTap: () {
        Navigator.push(
          context,
          PageRouteBuilder(
            transitionDuration: TarteelTokens.motion,
            reverseTransitionDuration: TarteelTokens.motion,
            pageBuilder: (context, animation, secondaryAnimation) =>
                const SurahPage(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) =>
                    FadeTransition(
                        opacity: CurvedAnimation(
                            parent: animation,
                            curve: TarteelTokens.motionCurve),
                        child: child),
          ),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: NeuBox(
          sigmaX: 3,
          sigmaY: 3,
          border: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        // picture
                        SizedBox(
                          width: 60,
                          height: 60,
                          child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.asset(
                                "assets/images/quran.jpg",
                                fit: BoxFit.cover,
                              )),
                        ),

                        const SizedBox(width: 10),

                        Semantics(
                          container: true,
                          button: true,
                          label: 'فتح المشغّل',
                          onTap: () => Navigator.push(
                            context,
                            PageRouteBuilder(
                              transitionDuration: TarteelTokens.motion,
                              reverseTransitionDuration: TarteelTokens.motion,
                              pageBuilder:
                                  (context, animation, secondaryAnimation) =>
                                      const SurahPage(),
                              transitionsBuilder: (context, animation,
                                      secondaryAnimation, child) =>
                                  FadeTransition(
                                      opacity: CurvedAnimation(
                                          parent: animation,
                                          curve: TarteelTokens.motionCurve),
                                      child: child),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Surah title
                              ValueListenableBuilder(
                                valueListenable:
                                    pageManager.currentSurahArabicTitleNotifier,
                                builder: (_, surah, __) => Text(
                                  surah,
                                  style: TextStyle(
                                      fontFamily:
                                          TarteelTokens.headingFontFamily,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface),
                                ),
                              ),

                              // Recitator
                              ValueListenableBuilder(
                                valueListenable: pageManager.currentRecitator,
                                builder: (_, recitator, __) => Text(
                                    reciterNameAr(recitator.name),
                                    style: TextStyle(
                                        fontFamily:
                                            TarteelTokens.bodyFontFamily,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .inversePrimary)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // play pause Button
                    ValueListenableBuilder(
                        valueListenable: pageManager.playButtonNotifier,
                        builder: (_, value, __) {
                          switch (value) {
                            case ButtonState.loading:
                              return const Center(
                                  child: CircularProgressIndicator());
                            case ButtonState.paused:
                              // عقدة منفصلة مسمّاة للزرار (مش مدموجة في
                              // اسم السورة) — قارئ الشاشة يعرف إن دي تشغيل.
                              return Semantics(
                                container: true,
                                button: true,
                                excludeSemantics: true,
                                label: 'تشغيل',
                                onTap: pageManager.play,
                                child: IconButton(
                                  tooltip: 'تشغيل',
                                  icon: const Icon(Icons.play_arrow),
                                  onPressed: pageManager.play,
                                ),
                              );
                            case ButtonState.playing:
                              return Semantics(
                                container: true,
                                button: true,
                                excludeSemantics: true,
                                label: 'إيقاف مؤقت',
                                onTap: pageManager.pause,
                                child: IconButton(
                                    tooltip: 'إيقاف مؤقت',
                                    onPressed: pageManager.pause,
                                    icon: const Icon(Icons.pause)),
                              );
                          }
                        }),
                  ],
                ),
              ),

              // song duration progress
              ValueListenableBuilder(
                  valueListenable: pageManager.progressNotifier,
                  builder: (_, value, __) {
                    final double currentPos;

                    if (value.total.inSeconds == 0) {
                      currentPos = 0;
                    } else {
                      currentPos =
                          value.current.inSeconds / value.total.inSeconds;
                    }

                    return ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(8)),
                      child: LinearProgressIndicator(
                          value: currentPos,
                          color: Theme.of(context).colorScheme.primary,
                          backgroundColor:
                              Theme.of(context).colorScheme.outlineVariant,
                          minHeight: 5),
                    );
                  }),
            ],
          ),
        ),
      ),
    );
  }
}

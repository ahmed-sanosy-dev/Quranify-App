import 'package:flutter/material.dart';
import 'package:quran_fi/components/drill_chevron.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/components/adhan_exact_banner.dart';
import 'package:quran_fi/components/notification_permission_banner.dart';
import 'package:quran_fi/components/modal_sheet_player.dart';
import 'package:quran_fi/components/recently_played_card.dart';
import 'package:quran_fi/components/surah_icon.dart';
import 'package:quran_fi/components/surah_shapes.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/components/surah_tile.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/services/khatma_wird.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/components/hijri_banner.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/last_session.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

class SurahsPage extends StatefulWidget {
  const SurahsPage({
    super.key,
    required this.surahIconKey,
    required this.surahs,
    required this.isFavoritesPage,
    required this.isListView,
    this.isSearching = false,
    this.pagesLoader,
    this.now,
  });

  /// للاختبار والجولدن: «النهاردة» في بطاقة الختمة. بدونه `DateTime.now()`،
  /// والجولدن كان بيتغيّر كل يوم بزيادة يوم واحد في «ورد النهاردة» (٢٧٨ بكسل).
  final DateTime? now;

  /// تحميل تقسيم المصحف — حقن للاختبارات، وإلا بيحمّل من الأصل.
  final Future<MushafPages> Function()? pagesLoader;

  final GlobalKey surahIconKey;
  final List<Surah> surahs;
  final bool isFavoritesPage;
  final bool isListView;

  /// R1 (١٢ ديسمبر ٢٠٢٦): البحث بنتيجة صفر كان بيعرض رسالة «لا مفضلة بعد»
  /// حتى على الرئيسية، فالمستخدم ما كانش يعرف إذا التطبيق بيدوّر ولا لأ.
  final bool isSearching;

  @override
  State<SurahsPage> createState() => _SurahsPageState();
}

class _SurahsPageState extends State<SurahsPage> {
  final pageManager = getIt<PageManager>();

  // go to surah with index surahIndex
  Future<MushafPages> _loadPages() async {
    final mushaf = await const QuranRepository().load();
    return MushafPages.load(mushaf: mushaf);
  }

  /// فشل فتح السورة: رسالة مفهومة وزر إعادة محاولة بدل دوسة ساكتة.
  void _showOpenFailed(Surah surah) {
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.openSurahFailed),
        action: SnackBarAction(
          label: l10n.retry,
          onPressed: () => goToSurah(surah),
        ),
      ));
  }

  Future<void> goToSurah(Surah surah) async {
    // update current surah index
    final pageManager = getIt<PageManager>();
    pageManager.playSurah(surah);

    // التبويب بيفتح سطح §١٩ (المصحف بالصفحات) على أول صفحة فيها السورة،
    // مش سطح السورة المبسّط. السبب: ٣ أسطح قراءة لنفس النص، وواحد بس
    // مطابق للمواصفات — والمستخدم مش المفروض يدوّر عليه.
    MushafPages pages;
    try {
      pages = await (widget.pagesLoader ?? _loadPages)();
    } catch (_) {
      // الدوسة ماينفعش تبقى ميتة: رسالة + إعادة محاولة.
      if (!mounted) return;
      _showOpenFailed(surah);
      return;
    }
    if (!mounted) return;
    final mushaf = pages.mushaf;
    final firstPage = pages.pageOfVerse(surah.id, 1);

    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: TarteelTokens.motion,
        reverseTransitionDuration: TarteelTokens.motion,
        pageBuilder: (context, animation, secondaryAnimation) =>
            MushafPagesPage(
          mushaf: mushaf,
          pages: pages,
          initialPage: firstPage,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
                opacity: CurvedAnimation(
                    parent: animation, curve: TarteelTokens.motionCurve),
                child: child),
      ),
    );
  }

  /// R1 (١٢ ديسمبر ٢٠٢٦): البحث بنتيجة صفر كان بيعرض رسالة «لا مفضلة بعد»
  /// على المفضلة، و**ما كانش بيعرض أي حاجة** على الرئيسية. الرسالة دي موحّدة
  /// للاتنين.
  Widget noResults(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off,
                size: 40, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: TarteelTokens.spaceSm),
            const Text(
              'مفيش نتايج',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              'جرّب كلمة تانية أو امسح البحث',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (!widget.isFavoritesPage)
          widget.isSearching && widget.surahs.isEmpty
              ? noResults(context)
              : CustomScrollView(
                  slivers: [
                    // التاريخ الهجري في الرئيسية (طلب أحمد، ١٠ ديسمبر ٢٠٢٦)، والضغط
                    // عليه يفتح مواقيت الصلاة.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          TarteelTokens.spaceMd,
                          TarteelTokens.spaceSm,
                          TarteelTokens.spaceMd,
                          0,
                        ),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: HijriBanner(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => const PrayerTimesPage()),
                            ),
                          ),
                        ),
                      ),
                    ),

                    // إذن الإشعارات مقفول؟ سطر واحد وزرار، مش مودال.
                    const SliverToBoxAdapter(
                      child: NotificationPermissionBanner(),
                    ),

                    // ١٧ ديسمبر ٢٠٢٦: «الأذان مش هيرنّ في وقته» بقى كارت في
                    // التخطيط بيدفع المحتوى، بدل SnackBar كان بيغطي «كل السور»
                    // بألوان مش من اللوحة (تباين الزرار كان ١٫٨٤:١).
                    const SliverToBoxAdapter(child: AdhanExactBanner()),

                    // عيب ع٢: «كمّل من حيث وقفت» أول ما يفتح التطبيق.
                    resumeBlock(),

                    // Recently Played
                    recentlyPlayedBlock(),

                    // مدخل الختمة في الرئيسية (طلب أحمد، ١٠ ديسمبر ٢٠٢٦): كان
                    // مدخلها الوحيد صفًا داخل الإعدادات فما كانش ظاهرًا.
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          TarteelTokens.spaceMd,
                          TarteelTokens.spaceMd,
                          TarteelTokens.spaceMd,
                          0,
                        ),
                        child: _KhatmaEntryCard(
                          now: widget.now,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const KhatmaPage()),
                          ),
                        ),
                      ),
                    ),

                    const SliverToBoxAdapter(
                      child: SizedBox(
                        height: 25,
                      ),
                    ),

                    SliverToBoxAdapter(
                      // هامش أفقي مثل هامش الكروت تحته: العنوان كان ملزوقًا في حرف
                      // الشاشة في RTL بلا أي هامش (ملاحظة المراجعة 10 ديسمبر).
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: TarteelTokens.spaceMd),
                        child: Text(
                          AppLocalizations.of(context).allSurahs,
                          style: TextStyle(
                            fontFamily: TarteelTokens.headingFontFamily,
                            fontSize: 25,
                            fontWeight: FontWeight.w700,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 10)),
                    // All Surahs
                    surahsBody(),
                    const SliverToBoxAdapter(
                      child: SizedBox(
                        height: 100,
                      ),
                    )
                  ],
                )
        else
          widget.surahs.isEmpty
              ? widget.isSearching
                  ? noResults(context)
                  // لغة الأسطح: صندوق الحالة الفاضية (١٦٨dp) بنصوص التصميم
                  // النهائية — «اسحب السورة يمينًا ثم اختر «مفضلة»».
                  : Center(
                      child: SurfaceStateBox.emptyFavorites(context),
                    )
              : CustomScrollView(slivers: [
                  surahsBody(),
                  // مساحة سفلية: المحتوى بيعدّي تحت الشريط العائم (١٠٦)
                  // وفوقه مشغّل الصوت الصغير.
                  const SliverToBoxAdapter(
                    child: SizedBox(
                      height: TarteelTokens.navScrimHeight + 96,
                    ),
                  )
                ]),

        // little AudioPlayer
        ValueListenableBuilder(
          valueListenable: pageManager.currentSongTitleNotifier,
          builder: (_, surah, __) {
            if (surah == "") {
              return const SizedBox(
                width: 0,
                height: 0,
              );
            } else {
              return const Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    // المشغّل الصغير فوق الشريط العائم، مش تحته.
                    padding: EdgeInsets.fromLTRB(
                      18.0,
                      0,
                      18,
                      TarteelTokens.navBarHeight +
                          TarteelTokens.navBottomGap +
                          8,
                    ),
                    child: LittleAudioPlayer(),
                  ));
            }
          },
        ),
      ],
    );
  }

  /// جسم القائمة حسب الشكل المختار في الإعدادات (قرار أحمد 9 ديسمبر 2026).
  ///
  /// الشكل الحالي يحتفظ بمساره القديم (قائمة أو شبكة حسب زر العرض)، والثلاثة
  /// الجديدة لها مسارها في [SurahShapesSliver].
  Widget surahsBody() {
    final shape = context.watch<ViewShapeProvider>().listShape;
    if (shape == SurahListShape.current) {
      return widget.isListView ? allSurahsList() : allSurahsGrid();
    }
    return SurahShapesSliver(
      shape: shape,
      surahs: widget.surahs,
      surahIconKey: widget.surahIconKey,
      onTap: (surah) => pageManager.isChooseMode.value
          ? pageManager.chooseSurah(surah)
          : goToSurah(surah),
      onLongPress: (surah) {
        if (!pageManager.isChooseMode.value) {
          pageManager.switchChooseMode();
        }
        pageManager.chooseSurah(surah);
      },
    );
  }

  // Widget for GridView of all Surahs
  Widget allSurahsGrid() => SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3, childAspectRatio: 0.85),

        //crossAxisCount: 3,
        itemCount: widget.surahs.length,
        itemBuilder: (context, index) {
          // get individual surah
          final Surah surah = widget.surahs[index];
          // return list tile UI
          return ValueListenableBuilder(
              valueListenable: pageManager.choosedSurahs,
              builder: (_, choosedSurahs, __) => ValueListenableBuilder(
                  valueListenable: pageManager.isChooseMode,
                  builder: (_, isChooseMode, __) {
                    bool isChosen = choosedSurahs.contains(surah);
                    // تسمية عربية لقارئ الشاشة على عنصر السورة (FR-24).
                    return Semantics(
                      label: surah.arabicTitle,
                      button: true,
                      child: GestureDetector(
                        onLongPress: () {
                          pageManager.switchChooseMode();
                          pageManager.chooseSurah(surah);
                        },
                        // if page is in choose mode the user should trigger the method to choose surahs, else he should go to the surah page
                        onTap: () => isChooseMode
                            ? pageManager.chooseSurah(surah)
                            : goToSurah(surah),
                        child: SurahIcon(
                          // R5: index == 0 عشان المفتاح يترسم مع أول عنصر.
                          key: index == 0 ? widget.surahIconKey : null,
                          surah: surah,
                          isChooseMode: isChooseMode,
                          isChosen: isChosen,
                        ),
                      ),
                    );
                  }));
        },
      );

// Widget for List View of all Surahs
  Widget allSurahsList() => SliverList.builder(
        //shrinkWrap: true,
        itemCount: widget.surahs.length,
        itemBuilder: (context, index) {
          // get individual surah
          final Surah surah = widget.surahs[index];
          // return list tile UI
          // R5 (١٢ ديسمبر ٢٠٢٦): كان فيه عقدتين بنفس الحدود بالحرف — واحدة
          // ليبل بالاسم (مش قابلة للضغط) وواحدة للصف القابل للضغط — فقارئ
          // الشاشة يقول الاسم مرتين، وأداة التحكم الصوتي ما تقدرش تفتح السورة
          // من الليبل. MergeSemantics بتعمل عقدة واحدة: النص الكامل + الضغط.
          return GestureDetector(
            // اللمس الطويل مسجّل على العقدة الداخلية المسمّاة، فمش محتاج عقدة
            // تانية من غير اسم (كانت بتطلع عقدة بـlongPress بلا label).
            excludeFromSemantics: true,
            onLongPress: () {
              pageManager.switchChooseMode();
              pageManager.chooseSurah(surah);
            },
            child: ValueListenableBuilder(
                valueListenable: pageManager.isChooseMode,
                builder: (_, isChooseMode, __) {
                  return ValueListenableBuilder(
                      valueListenable: pageManager.choosedSurahs,
                      builder: (_, chosenSurahs, __) {
                        final isChosen = chosenSurahs.contains(surah);
                        // R5 (١٢ ديسمبر ٢٠٢٦): الغلاف المسمّى (Semantics
                        // label) اتشال. كان بيعمل عقدتين بنفس الحدود — ليبل
                        // بالاسم (مش زرار) وصف قابل للضغط — فقارئ الشاشة كان
                        // يقول الاسم مرتين. عقدة الصف بقت واحدة من SurahTile
                        // نفسها: «٢ / البقرة / مدنية · ٢٨٦ آية» + الضغط، وزر
                        // القلب جواها بيفضل عقدة مستقلة مسمّاة.
                        return SurahTile(
                          // R5: مفتاح الجولة لازم يترسم في وضع القائمة كمان،
                          // مش في الشبكة بس — القائمة هي الافتراضي.
                          key: index == 0 ? widget.surahIconKey : null,
                          surah: surah,
                          onSlide: (context) =>
                              addSurahToPlaylist(context, surah),
                          onTap: () => isChooseMode
                              ? pageManager.chooseSurah(surah)
                              : goToSurah(surah),
                          isChosen: isChosen,
                        );
                      });
                }),
          );
        },
      );

  // Widget for recently played list
  /// بطاقة الاستكمال: بتظهر بس لما يكون فيه وقفة محفوظة ومفيش تشغيل حالي.
  Widget resumeBlock() => ValueListenableBuilder<LastSession?>(
        valueListenable: pageManager.resumeNotifier,
        builder: (_, session, __) {
          if (session == null) {
            return const SliverToBoxAdapter(child: SizedBox.shrink());
          }
          return ValueListenableBuilder<String>(
            valueListenable: pageManager.currentSongTitleNotifier,
            builder: (_, playing, __) {
              if (playing.isNotEmpty) {
                return const SliverToBoxAdapter(child: SizedBox.shrink());
              }
              final surah = Surah(
                id: session.surahId,
                title: session.surahTitle,
                arabicTitle: session.arabicTitle,
              );
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    TarteelTokens.spaceMd,
                    TarteelTokens.spaceSm,
                    TarteelTokens.spaceMd,
                    0,
                  ),
                  child: _ResumeCard(
                    session: session,
                    onTap: () => goToSurah(surah),
                  ),
                ),
              );
            },
          );
        },
      );

  Widget recentlyPlayedBlock() => SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceMd),
              child: Text(
                AppLocalizations.of(context).recentlyPlayed,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            // recently played Surahs
            SizedBox(height: 120, child: recentlyPlayedList())
          ],
        ),
      );

  Widget recentlyPlayedList() => ValueListenableBuilder(
      valueListenable: pageManager.recentlyPlayedNotifier,
      builder: (_, recentlyPlayed, __) => recentlyPlayed.isEmpty
          ? Center(
              child: Text(
                AppLocalizations.of(context).noSurahsPlayed,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 14,
                  // لون صريح من اللوحة: النص الافتراضي كان 1.14:1 على الخلفية الغامقة.
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            )
          : ListView.builder(
              //shrinkWrap: true,
              scrollDirection: Axis.horizontal,
              itemCount: recentlyPlayed.length,
              // تسمية عربية لقارئ الشاشة على بطاقة «اتسمع قريبًا» (FR-24).
              itemBuilder: (context, index) => Semantics(
                  label: recentlyPlayed[index].arabicTitle,
                  button: true,
                  child: InkWell(
                      onTap: () => goToSurah(recentlyPlayed[index]),
                      child: RecentlyPlayedCard(surah: recentlyPlayed[index]))),
            ));
}

/// بطاقة «الختمة» في الرئيسية: مدخل واضح، وبيبان فيها ورد النهاردة لو فيه
/// ختمة نشطة (إعادة تصميم الختمة، ١٠ ديسمبر ٢٠٢٦).
class _KhatmaEntryCard extends StatefulWidget {
  const _KhatmaEntryCard({required this.onTap, this.now});

  final VoidCallback onTap;

  /// تاريخ ثابت للاختبار والجولدن؛ وإلا `DateTime.now()`.
  final DateTime? now;

  @override
  State<_KhatmaEntryCard> createState() => _KhatmaEntryCardState();
}

class _KhatmaEntryCardState extends State<_KhatmaEntryCard> {
  KhatmaRunsStore? _store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!getIt.isRegistered<KhatmaRunsStore>()) return;
    final store = getIt<KhatmaRunsStore>();
    await store.load();
    if (!mounted) return;
    setState(() => _store = store);
  }

  String get _subtitle {
    // الرقم والكلام من `KhatmaWird` — نفس المصدر اللي سطر «ورد اليوم» في
    // الرئيسية بيقرا منه، عشان السطرين ما يقولوش حاجتين مختلفين.
    final wird = KhatmaWird.of(_store?.active, widget.now ?? DateTime.now());
    if (wird == null) return 'اقرأ القرآن كاملًا بخطة أيام';
    // **الكلام زي ما هو بالحرف** — اللي اتغيّر هو مصدر الرقم بس، عشان
    // السطر ده وسطر الرئيسية ما يقدروش يقولوا رقمين مختلفين عن نفس الورد.
    return wird.surahsCardLine;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: 0.12),
        colors.surface,
      ),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TarteelTokens.spaceMd,
            vertical: TarteelTokens.spaceSm,
          ),
          child: Row(
            children: [
              Icon(Icons.flag_outlined, color: colors.primary),
              const SizedBox(width: TarteelTokens.spaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الختمة',
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _subtitle,
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        height: 1.4,
                        color: colors.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
              const DrillChevron(size: 14),
            ],
          ),
        ),
      ),
    );
  }
}

/// موضع الوقوف «د:ثث» بأرقام عربية-هندية.
///
/// ١٦ ديسمبر ٢٠٢٦: كان `'$minutes:$seconds'` بأرقام لاتينية، والجولدن كشفها
/// (`8:32` في `home-resume.png`). كل رقم المستخدم بيعدّه عربي-هندي.
String sessionClockLabel(Duration duration) {
  final minutes = duration.inMinutes;
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  return arabicDigits('$minutes:$seconds');
}

/// بطاقة «كمّل من حيث وقفت»: آخر سورة وموضع الوقوف بعد إعادة فتح التطبيق.
class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.session, required this.onTap});

  final LastSession session;
  final VoidCallback onTap;

  static String _clock(Duration duration) => sessionClockLabel(duration);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: 0.14),
        colors.surface,
      ),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TarteelTokens.spaceMd,
            vertical: TarteelTokens.spaceSm,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primary,
                  shape: BoxShape.circle,
                ),
                // onPrimary يساوي accent في هذا الثيم، فالأيقونة كانت تختفي
                // داخل الدائرة؛ لون السطح بيضمن تباينًا في الوضعين.
                child: Icon(Icons.play_arrow_rounded,
                    size: 26, color: colors.surface),
              ),
              const SizedBox(width: TarteelTokens.spaceSm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context).resumeTitle,
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        color: colors.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${session.arabicTitle} · ${_clock(session.position)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

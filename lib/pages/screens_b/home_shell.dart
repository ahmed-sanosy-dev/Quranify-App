import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/services/khatma_wird.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// آية اليوم كما تظهر في القاع: النص + اسم السورة + رقم الآية.
class SbVerse {
  const SbVerse({
    required this.text,
    required this.surahName,
    required this.ayah,
  });

  final String text;
  final String surahName;
  final int ayah;
}

/// آخر ما شغّلت: السورة + موضع التلاوة.
class SbRecentPlay {
  const SbRecentPlay({
    required this.surah,
    this.position = Duration.zero,
    this.total = Duration.zero,
  });

  final Surah surah;
  final Duration position;
  final Duration total;

  bool get hasPosition => total > Duration.zero;
}

/// بيانات القشرة.
class SbHomeData {
  const SbHomeData({
    this.recent,
    this.favorites = const <Surah>[],
    this.verse,
    this.wird,
  });

  final SbRecentPlay? recent;
  final List<Surah> favorites;
  final SbVerse? verse;

  /// ورد اليوم — `null` لما مفيش خطة شغالة، والسطر بيختفي خالص.
  /// مصدره `KhatmaWird` (نفس مصدر بطاقة «الختمة» في شاشة السور).
  final KhatmaWird? wird;

  bool get isEmpty =>
      recent == null && favorites.isEmpty && verse == null && wird == null;
}

/// القشرة — تصميم `shell_*` (٦ فريمات).
///
/// الشكل من الفريم: عنوان «ترتيل» وتحيّة، ثم مدخل بحث، ثم «آخر ما شغّلت»
/// (بطاقة بسورة وموضع وزر تشغيل)، ثم «المفضلة» (شرائح أسماء)، ثم «آية اليوم»
/// (نص بخط Amiri + سطر ذهبي)، وشريط التنقل في القاع.
///
/// **الشريط مكوّن موجود** (`TarteelBottomNav`) — الشاشة بتستدعيه ومبتعملش نسخة
/// تانية. الشاشة مش بتغيّر التبويب بنفسها: `onSelected` بتروح للباني.
///
/// **آية اليوم مش بتتحمّل هنا:** النص بييجي من نفس مصدر الودجت
/// (`DailyVerses` + `QuranRepository`) والباني بيمرّره، لأن تحميل المصحف كامل
/// عشان آية واحدة في الرئيسية مش شغل شاشة.
class HomeShellB extends StatefulWidget {
  const HomeShellB({
    super.key,
    this.load,
    this.verse,
    this.selectedIndex = 1,
    this.onSelected,
    this.onSearch,
    this.onLongPressSurah,
    this.onOpenSurah,
    this.onOpenMushaf,
    this.onPlayRecent,
  });

  /// مصدر البيانات. الافتراضي: `PageManager` المسجّل + [verse].
  final Future<SbHomeData> Function()? load;

  /// آية اليوم — من مصدرها في التطبيق، مش محسوبة هنا.
  final SbVerse? verse;

  final int selectedIndex;
  final ValueChanged<int>? onSelected;

  /// فتح شاشة البحث (مدخل البحث مش حقل إدخال).
  final VoidCallback? onSearch;

  final ValueChanged<Surah>? onOpenSurah;

  /// الضغط المطوّل = اختيار السور (choose mode). كان شغّال في الشاشة
  /// القديمة في ٣ مواضع واتشال مع التصميم الجديد.
  final ValueChanged<Surah>? onLongPressSurah;
  final VoidCallback? onOpenMushaf;
  final ValueChanged<SbRecentPlay>? onPlayRecent;

  @override
  State<HomeShellB> createState() => _HomeShellBState();
}

class _HomeShellBState extends State<HomeShellB>
    with SbLoadMixin<HomeShellB, SbHomeData> {
  @override
  Future<SbHomeData> loadData() async {
    if (widget.load != null) return widget.load!();
    Surah? recentSurah;
    List<Surah> favorites = const <Surah>[];
    if (GetIt.I.isRegistered<PageManager>()) {
      final PageManager pageManager = GetIt.I<PageManager>();
      favorites = List<Surah>.unmodifiable(pageManager.favoritesNotifier.value);
      if (pageManager.recentlyPlayedNotifier.value.isNotEmpty) {
        recentSurah = pageManager.recentlyPlayedNotifier.value.first;
      }
    }
    return SbHomeData(
      recent: recentSurah == null ? null : SbRecentPlay(surah: recentSurah),
      favorites: favorites,
      verse: widget.verse,
    );
  }

  @override
  bool isEmptyData(SbHomeData value) => value.isEmpty;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = AppLocalizations.of(context);
    final TarteelPalette palette = context.tarteelPalette;
    final SbHomeData data = sbValue ?? const SbHomeData();
    return Scaffold(
      backgroundColor: palette.background,
      // المحتوى بيعدّي تحت الشريط العائم وبيتلاشى في الستارة.
      extendBody: true,
      bottomNavigationBar: TarteelBottomNav(
        items: tarteelNavItems(l10n),
        selectedIndex: widget.selectedIndex,
        onSelected: widget.onSelected ?? (int _) {},
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            TarteelTokens.spaceMd,
            TarteelTokens.spaceXs,
            TarteelTokens.spaceMd,
            TarteelNavGeometry.contentBottomPadding(context),
          ),
          children: <Widget>[
            Text(
              SbStrings.homeTitle,
              style: sbHeadline(context),
            ),
            const SizedBox(height: 2),
            Text(
              SbStrings.homeGreeting,
              style: sbBody(context, size: 13.5).copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            // ورد اليوم: بيظهر بس لما يكون فيه خطة شغالة. مفيش خطة = مفيش
            // سطر، ومفيش «٠ صفحة».
            if (data.wird != null) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                data.wird!.line,
                key: const ValueKey<String>('sb-home-wird'),
                style: sbBody(context, size: 12).copyWith(color: palette.gold),
              ),
            ],
            const SizedBox(height: 14),
            SbSearchButton(
              hint: SbStrings.homeSearchHint,
              onTap: widget.onSearch,
            ),
            const SizedBox(height: TarteelTokens.spaceXs),
            ...switch (sbPhase) {
              SbPhase.loading => <Widget>[
                  const SizedBox(height: 18),
                  const SbLoadingView(rows: 3, rowHeight: 68),
                ],
              SbPhase.error => <Widget>[
                  SbErrorView(
                    title: SbStrings.homeErrorTitle,
                    hint: SbStrings.homeErrorHint,
                    onRetry: () => setState(reload),
                  ),
                ],
              SbPhase.empty => <Widget>[
                  SbEmptyView(
                    icon: Icons.menu_book_outlined,
                    title: SbStrings.homeEmptyTitle,
                    hint: SbStrings.homeEmptyHint,
                    action: SbPrimaryButton(
                      label: SbStrings.homeEmptyAction,
                      icon: Icons.menu_book_outlined,
                      onPressed: widget.onOpenMushaf,
                    ),
                  ),
                ],
              SbPhase.ready => <Widget>[
                  _HomeSections(
                    data: data,
                    onOpenSurah: widget.onOpenSurah,
                    onPlayRecent: widget.onPlayRecent,
                    onLongPressSurah: widget.onLongPressSurah,
                  ),
                ],
            },
          ],
        ),
      ),
    );
  }
}

class _HomeSections extends StatelessWidget {
  const _HomeSections({
    required this.data,
    required this.onOpenSurah,
    required this.onPlayRecent,
    this.onLongPressSurah,
  });

  final SbHomeData data;
  final ValueChanged<Surah>? onOpenSurah;
  final ValueChanged<SbRecentPlay>? onPlayRecent;
  final ValueChanged<Surah>? onLongPressSurah;

  @override
  Widget build(BuildContext context) {
    final TarteelPalette palette = context.tarteelPalette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (data.recent != null) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(
              SbStrings.homeRecent,
              style: sbSectionLabel(context, color: palette.accent),
            ),
          ),
          _RecentCard(
            recent: data.recent!,
            onPlay: onPlayRecent,
          ),
        ],
        if (data.favorites.isNotEmpty) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Text(
              SbStrings.homeFavorites,
              style: sbSectionLabel(context, color: palette.accent),
            ),
          ),
          Wrap(
            spacing: TarteelTokens.spaceXs,
            runSpacing: TarteelTokens.spaceXs,
            children: <Widget>[
              for (final Surah surah in data.favorites)
                _FavoriteChip(
                  key: ValueKey<String>('sb-home-fav-${surah.id}'),
                  label: surah.arabicTitle,
                  onTap: onOpenSurah == null
                      ? null
                      : () => onOpenSurah!(surah),
                  onLongPress: onLongPressSurah == null
                      ? null
                      : () => onLongPressSurah!(surah),
                ),
            ],
          ),
        ],
        // بطاقة «الختمة» — الفريم فيه سطر «ورد اليوم»، والسطر مش بديل عن
        // البطاقة: البطاقة فيها مدى الصفحات والباقي.
        if (data.wird != null) ...<Widget>[
          const SizedBox(height: 14),
          _KhatmaCard(wird: data.wird!),
        ],
        if (data.verse != null) ...<Widget>[
          const SizedBox(height: 18),
          _VerseCard(verse: data.verse!),
        ],
      ],
    );
  }
}

/// بطاقة «الختمة»: مدى الصفحات والباقي من نفس `KhatmaWird` اللي بيغذّي
/// سطر «ورد اليوم» — رقم واحد، مكان واحد.
class _KhatmaCard extends StatelessWidget {
  const _KhatmaCard({required this.wird});

  final KhatmaWird wird;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      key: const ValueKey<String>('sb-home-khatma'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        border: Border.all(color: palette.lineColor),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.flag_outlined, size: 18, color: palette.accent),
          const SizedBox(width: TarteelTokens.spaceSm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(SbStrings.khatmaTitle, style: sbSectionLabel(context)),
                const SizedBox(height: 3),
                Text(wird.cardPages, style: sbCaption(context)),
                Text(wird.cardRemaining, style: sbCaption(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة «آخر ما شغّلت»: السورة + الموضع + زر تشغيل.
class _RecentCard extends StatelessWidget {
  const _RecentCard({required this.recent, required this.onPlay});

  final SbRecentPlay recent;
  final ValueChanged<SbRecentPlay>? onPlay;

  @override
  Widget build(BuildContext context) {
    final TarteelPalette palette = context.tarteelPalette;
    final bool enabled = onPlay != null;
    return Semantics(
      button: enabled,
      enabled: enabled,
      // لافتة قارئ الشاشة للكارت — كانت ناقصة (النص `homeOpenSurah` كان
      // معرّف ومش مستخدم).
      label: '${SbStrings.homeOpenSurah}: ${recent.surah.arabicTitle}',
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        child: InkWell(
          onTap: enabled ? () => onPlay!(recent) : null,
          borderRadius: BorderRadius.circular(kSbCardRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kSbCardRadius),
              border: Border.all(color: palette.lineColor),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        recent.surah.arabicTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sbBody(context, size: 14).copyWith(
                          fontWeight: FontWeight.w700,
                          color: enabled ? palette.text : palette.secondaryText,
                        ),
                      ),
                      if (recent.hasPosition)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            SbStrings.playbackPosition(
                              recent.position,
                              recent.total,
                            ),
                            style: sbCaption(context),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 9),
                IgnorePointer(child: SbPlayCircle()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// شريحة سورة في المفضلة: ٤٨dp على الأقل، والخامل بيتلوّن باهت.
class _FavoriteChip extends StatelessWidget {
  const _FavoriteChip({
    super.key,
    required this.label,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final TarteelPalette palette = context.tarteelPalette;
    final bool enabled = onTap != null;
    return Semantics(
      button: enabled,
      enabled: enabled,
      label: label,
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: kSbMinTapTarget,
              minWidth: kSbMinTapTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: palette.lineColor),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: sbBody(context, size: 11.5).copyWith(
                  fontWeight: FontWeight.w700,
                  color: enabled ? palette.secondaryText : palette.secondaryText,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// بطاقة آية اليوم: نص بخط Amiri في النص، وسطر ذهبي تحته.
class _VerseCard extends StatelessWidget {
  const _VerseCard({required this.verse});

  final SbVerse verse;

  @override
  Widget build(BuildContext context) {
    final TarteelPalette palette = context.tarteelPalette;
    return Container(
      key: const ValueKey<String>('sb-home-verse'),
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        border: Border.all(color: palette.lineColor),
      ),
      child: Column(
        children: <Widget>[
          Text(
            verse.text,
            key: const ValueKey<String>('sb-home-verse-text'),
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            // آية على كارت — مش صفحة مصحف: خط النصوص (الحركات بتركب).
            style: sbVerseCard(context),
          ),
          const SizedBox(height: 10),
          Text(
            SbStrings.verseCaption(verse.surahName, verse.ayah),
            textAlign: TextAlign.center,
            style: sbSectionLabel(context, color: palette.gold),
          ),
        ],
      ),
    );
  }
}

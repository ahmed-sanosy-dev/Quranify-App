import 'package:flutter/material.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/pages/tilawa_video_page.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// الفيديو — تصميم `videos_*` (٦ فريمات).
///
/// الشكل من الفريم: بطاقة لكل تلاوة — مصغّرة ٩٦×٦٤ بنصف قطر ١٢ فيها أيقونة
/// تشغيل والمدة، وبجانبها اسم السورة وقارئها في سطر واحد يقصّ بـellipsis.
///
/// **المدة رقم واحد في مكان واحد:** بتتقري في شارة المصغّرة بس، ومش مكررة
/// في السطر تحتها.
class VideosScreenB extends StatefulWidget {
  const VideosScreenB({
    super.key,
    this.load,
    this.onOpen,
    this.onOpenMushaf,
    this.onStop,
    this.onDownload,
    this.onBack,
  });

  /// مصدر المقاطع. الافتراضي: `tilawaVideos` المخزّنة مع التطبيق.
  final Future<List<TilawaVideo>> Function()? load;

  /// فتح المقطع (المشغّل مش شغل الشاشة دي).
  /// فتح تلاوة. الافتراضي: مشغّل الفيديو داخل التطبيق — قبل كده كان null،
  /// فالبطاقات كانت بتتبني بلا `onTap` والمستخدم يدوس على تلاوة ومفيش حاجة
  /// بتحصل. ده كان السلوك الوحيد الموجود في النسخة القديمة (`VideosPage`)
  /// ومش موجود هنا، فاتنقل قبل ما القديمة تتشال.
  final ValueChanged<TilawaVideo>? onOpen;

  /// إيقاف التشغيل — كان في الشاشة القديمة («إيقاف»).
  final VoidCallback? onStop;

  /// «افتح المصحف» في الحالة الفاضية.
  final VoidCallback? onOpenMushaf;

  /// «تنزيل المقطع» في حالة الخطأ.
  final VoidCallback? onDownload;

  final VoidCallback? onBack;

  @override
  State<VideosScreenB> createState() => _VideosScreenBState();
}

class _VideosScreenBState extends State<VideosScreenB>
    with SbLoadMixin<VideosScreenB, List<TilawaVideo>> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _controller.clear();
    setState(() => _query = '');
  }

  /// البحث بالاسم — كان في الشاشة القديمة واتشال (والنص موجود ومش مستخدم).
  List<TilawaVideo> _visible(List<TilawaVideo> all) {
    final String needle = _query.trim();
    if (needle.isEmpty) return all;
    return all
        .where((TilawaVideo v) => v.surahName.contains(needle))
        .toList(growable: false);
  }

  @override
  Future<List<TilawaVideo>> loadData() =>
      widget.load?.call() ?? Future<List<TilawaVideo>>.value(tilawaVideos);

  @override
  bool isEmptyData(List<TilawaVideo> value) => value.isEmpty;

  @override
  Widget build(BuildContext context) {
    final List<TilawaVideo> videos = sbValue ?? const <TilawaVideo>[];
    return SbScreen(
      title: SbStrings.videosTitle,
      subtitle: switch (sbPhase) {
        SbPhase.loading => SbStrings.videosLoadingSubtitle,
        SbPhase.empty => SbStrings.videosEmptySubtitle,
        SbPhase.error => SbStrings.videosErrorSubtitle,
        SbPhase.ready => SbStrings.videosLabel(videos.length),
      },
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (sbPhase != SbPhase.loading && sbPhase != SbPhase.error)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              child: SbSearchField(
                hint: SbStrings.videosSearchHint,
                controller: _controller,
                onChanged: (String value) => setState(() => _query = value),
                onClear: _clearSearch,
              ),
            ),
          if (sbPhase == SbPhase.ready && widget.onStop != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceMd,
                TarteelTokens.spaceXs,
                TarteelTokens.spaceMd,
                0,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: SbGhostButton(
                  label: SbStrings.videosStop,
                  onPressed: widget.onStop,
                ),
              ),
            ),
          Expanded(
            child: switch (sbPhase) {
        SbPhase.loading => const SbLoadingView(rows: 3, rowHeight: 88),
        SbPhase.error => SbErrorView(
            title: SbStrings.videosErrorTitle,
            hint: SbStrings.videosErrorHint,
            onRetry: () => setState(reload),
            secondary: SbGhostButton(
              label: SbStrings.videosDownload,
              icon: Icons.download_outlined,
              onPressed: widget.onDownload,
            ),
          ),
        SbPhase.empty => SbEmptyView(
            icon: Icons.play_circle_outline,
            title: SbStrings.videosEmptyTitle,
            hint: SbStrings.videosEmptyHint,
            action: SbPrimaryButton(
              label: SbStrings.videosEmptyAction,
              icon: Icons.menu_book_outlined,
              onPressed: widget.onOpenMushaf,
            ),
          ),
            SbPhase.ready => ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              TarteelTokens.spaceMd,
              TarteelTokens.spaceSm,
              TarteelTokens.spaceMd,
              TarteelTokens.spaceXl,
            ),
            itemCount: _visible(videos).length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final TilawaVideo video = _visible(videos)[index];
              return _VideoCard(
                video: video,
                // الافتراضي: مشغّل الفيديو جوه التطبيق. من غيره البطاقة
                // بتتبني بلا onTap والدوسة بتعمل لا شيء.
                onTap: () {
                  final open = widget.onOpen;
                  if (open != null) {
                    open(video);
                    return;
                  }
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => TilawaVideoPage(video: video),
                  ));
                },
              );
            },
          ),
            },
          ),
        ],
      ),
    );
  }
}

/// بطاقة تلاوة واحدة. البطاقة كلها هدف اللمس (أكبر من ٤٨ في الاتجاهين).
class _VideoCard extends StatelessWidget {
  const _VideoCard({required this.video, required this.onTap});

  final TilawaVideo video;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final bool enabled = onTap != null;
    return Semantics(
      button: enabled,
      enabled: enabled,
      label: '${SbStrings.videoOpen}: سورة ${video.surahName}',
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(kSbCardRadius),
          child: Container(
            constraints: const BoxConstraints(minHeight: 88),
            padding: const EdgeInsets.all(TarteelTokens.spaceSm),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kSbCardRadius),
              border: Border.all(color: palette.lineColor),
            ),
            child: Row(
              children: <Widget>[
                _Thumbnail(seconds: video.seconds),
                const SizedBox(width: TarteelTokens.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'سورة ${video.surahName} كاملة',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sbBody(context, size: 13.5).copyWith(
                          fontWeight: FontWeight.w700,
                          color: enabled ? palette.text : palette.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tilawaVideoReciter,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sbCaption(context),
                      ),
                      const SizedBox(height: 3),
                      // المصدر والترخيص — شرط ترخيص (Public Domain Mark
                      // 1.0)، وكان في الشاشة القديمة واتشال.
                      Text(
                        SbStrings.hadithSourceOnly(tilawaVideoSourceName),
                        key: const ValueKey<String>('sb-video-source'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: sbCaption(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// مصغّرة ٩٦×٦٤: أيقونة تشغيل في النص والمدة في شارة أسفل اليمين.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.seconds});

  final int seconds;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return SizedBox(
      width: 96,
      height: 64,
      child: Stack(
        children: <Widget>[
          Container(
            width: 96,
            height: 64,
            decoration: BoxDecoration(
              color: palette.raisedSurface,
              borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
              border: Border.all(color: palette.lineColor),
            ),
            child: Icon(
              Icons.play_circle_outline,
              size: 26,
              color: palette.accent,
            ),
          ),
          PositionedDirectional(
            bottom: 4,
            start: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: palette.background.withValues(alpha: 0.82),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                SbStrings.mediaLength(seconds),
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.text,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

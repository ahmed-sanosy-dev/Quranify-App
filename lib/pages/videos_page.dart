import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:video_player/video_player.dart';

/// قسم الفيديوهات: تلاوات مرئية كاملة لكل سورة، بثّ من أرشيف الإنترنت العام.
///
/// الفيديوهات مش منزّلة مع التطبيق (حجمها بالجيجابايت)، بتُبثّ وقت التشغيل
/// بـvideo_player جوه التطبيق نفسه، بلا مفتاح وبلا حساب. المصدر والترخيص
/// مكتوبين في ترويسة القسم.
class VideosPage extends StatefulWidget {
  const VideosPage({super.key, this.videos = tilawaVideos});

  final List<TilawaVideo> videos;

  @override
  State<VideosPage> createState() => _VideosPageState();
}

class _VideosPageState extends State<VideosPage> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final videos = _filtered();
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('تلاوات مرئية')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TarteelTokens.spaceLg,
              TarteelTokens.spaceSm,
              TarteelTokens.spaceLg,
              TarteelTokens.spaceXs,
            ),
            child: TextField(
              controller: _controller,
              decoration: InputDecoration(
                hintText: 'دوّر على سورة',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TarteelTokens.spaceLg,
              TarteelTokens.spaceXs,
              TarteelTokens.spaceLg,
              TarteelTokens.spaceSm,
            ),
            child: Text(
              '$tilawaVideoReciter — بثّ من $tilawaVideoSourceName، '
              'ترخيص $tilawaVideoLicence.',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 11,
                height: 1.5,
                color: colors.outline,
              ),
            ),
          ),
          Expanded(
            child: videos.isEmpty
                ? Center(
                    child: Text(
                      'مفيش سورة بالبحث ده',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        color: colors.outline,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      TarteelTokens.spaceLg,
                      0,
                      TarteelTokens.spaceLg,
                      TarteelTokens.spaceXl,
                    ),
                    itemCount: videos.length,
                    separatorBuilder: (_, __) => Divider(
                      color: colors.outline.withValues(alpha: 0.2),
                      height: 1,
                    ),
                    itemBuilder: (context, index) {
                      final video = videos[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.play_circle_outline,
                            color: colors.primary),
                        title: Text(
                          'سورة ${video.surahName}',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 14,
                            color: colors.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          '${HijriDate.toArabicDigits(video.surahNumber)} — '
                          '${_durationLabel(video.seconds)}',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 11,
                            color: colors.outline,
                          ),
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TilawaVideoPage(video: video),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  List<TilawaVideo> _filtered() {
    final query = _query.trim();
    if (query.isEmpty) return widget.videos;
    return widget.videos
        .where((video) =>
            video.surahName.contains(query) ||
            video.surahNumber.toString() == query)
        .toList();
  }

  /// المدة بكلام عربي بدل صيغة mm:ss، عشان الأرقام والأفقي في النص العربي
  /// بيتقلبوا مع اتجاه الواجهة.
  static String _durationLabel(int seconds) {
    if (seconds < 60) {
      return '${HijriDate.toArabicDigits(seconds)} ثانية';
    }
    final minutes = seconds ~/ 60;
    return '${HijriDate.toArabicDigits(minutes)} دقيقة';
  }
}

/// مشغّل الفيديو: يفتح داخل التطبيق مع شريط تقدّم وزر تشغيل/إيقاف.
class TilawaVideoPage extends StatefulWidget {
  const TilawaVideoPage({super.key, required this.video});

  final TilawaVideo video;

  @override
  State<TilawaVideoPage> createState() => _TilawaVideoPageState();
}

class _TilawaVideoPageState extends State<TilawaVideoPage>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // وقف التلاوة الصوتية قبل الفيديو: مشغّل الفيديو مش تابع لجلسة الصوت،
    // فبدون السطر ده الاتنين بيشتغلوا مع بعض (عيب: صوتين في نفس الوقت).
    if (GetIt.I.isRegistered<PageManager>()) {
      GetIt.I<PageManager>().pause();
    }
    _open();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // الفيديو مالوش إشعار تحكّم، فلو التطبيق راح للخلفية أو الشاشة اتقفلت
    // الصوت بيفضل شغّال من غير أي وسيلة إيقاف. بنوقفه.
    if (state != AppLifecycleState.resumed) {
      _controller?.pause();
    }
  }

  static const String _errorMessage =
      'مش قادر يشغّل التلاوة دلوقتي. اتأكد من الاتصال وجرّب تاني.';

  Future<void> _open() async {
    final controller =
        VideoPlayerController.networkUrl(Uri.parse(widget.video.url));
    try {
      await controller.initialize();
      // المشغّل أحيانًا ما بيرميش استثناء لكن بيحط الخطأ في قيمته (فشل شبكة
      // في نص التحميل)، وكانت الشاشة تفضل مستطيل أسود بلا أي رسالة.
      if (controller.value.hasError) {
        throw StateError('video init error');
      }
      if (!mounted) {
        _disposeQuietly(controller);
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
        _error = null;
      });
      await controller.play();
    } catch (_) {
      // dispose نفسه بيرمي لو الإنشاء فشل، وكان الاستثناء بيهرب قبل ما
      // رسالة الخطأ تظهر، فالمستخدم يشوف مؤشر تحميل بيلف للأبد.
      _disposeQuietly(controller);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _errorMessage;
      });
    }
  }

  /// تنظيف المشغّل بلا انتظار.
  ///
  /// `dispose()` بيستنى اكتمال الإنشاء، ولو الإنشاء نفسه فشل (مفيش نت مثلًا)
  /// الـFuture ده بيفضل معلّق للأبد. الانتظار عليه كان بيخلّي رسالة الخطأ
  /// ما توصلش أبدًا والمستخدم يشوف مؤشر تحميل بيلف بلا نهاية.
  static void _disposeQuietly(VideoPlayerController controller) {
    unawaited(controller.dispose().catchError((Object _) {}));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // بدون pause() قبل dispose: الأمر غير المتزامن كان بيوصل بعد التخلص
    // من المشغّل فيرمي «used after being disposed». dispose بيوقف الصوت.
    final controller = _controller;
    if (controller != null) _disposeQuietly(controller);
    super.dispose();
  }

  /// إعادة المحاولة بعد فشل التحميل بدل ما المستخدم يخرج ويرجع.
  Future<void> _retry() async {
    final old = _controller;
    setState(() {
      _controller = null;
      _error = null;
      _loading = true;
    });
    if (old != null) _disposeQuietly(old);
    await _open();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final controller = _controller;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: Text('سورة ${widget.video.surahName}')),
      // الفيديو في Expanded: على شاشة قصيرة (موبايل بالعرض) النسخة القديمة
      // كانت بتفيض ٣٧ بكسل وتقصّر شريط التقدّم والإسناد. دلوقتي مساحة الفيديو
      // بتاخد المتاح والباقي بيتحسب تحتها.
      body: Column(
        children: [
          Expanded(
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: Center(
                child: AspectRatio(
                  aspectRatio:
                      controller != null && controller.value.isInitialized
                          ? controller.value.aspectRatio
                          : 16 / 9,
                  child: _body(colors, controller),
                ),
              ),
            ),
          ),
          if (controller != null)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceMd),
              child: VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                colors: VideoProgressColors(
                  playedColor: colors.primary,
                  bufferedColor: colors.outline.withValues(alpha: 0.4),
                  backgroundColor: colors.outline.withValues(alpha: 0.2),
                ),
              ),
            ),
          if (controller != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  iconSize: 40,
                  color: colors.primary,
                  icon: ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: controller,
                    builder: (context, value, _) => Icon(
                      value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                    ),
                  ),
                  onPressed: () {
                    if (controller.value.isPlaying) {
                      controller.pause();
                    } else {
                      controller.play();
                    }
                  },
                ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.all(TarteelTokens.spaceLg),
            child: Text(
              'المصدر: $tilawaVideoSourceName — $tilawaVideoLicence',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 11,
                color: colors.outline,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(ColorScheme colors, VideoPlayerController? controller) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TarteelTokens.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // الخلفية هنا سوداء دايمًا (مساحة الفيديو)، فلون `surface` في
              // الثيم الغامق كان بيطلع نص غامق على أسود = غير مقروء.
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 13,
                  height: 1.6,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: TarteelTokens.spaceSm),
              OutlinedButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text(
                  'جرّب تاني',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    color: Colors.white,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.white70),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_loading || controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return VideoPlayer(controller);
  }
}

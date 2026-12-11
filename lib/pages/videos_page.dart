import 'package:flutter/material.dart';
import 'package:quran_fi/consts/video_lectures.dart';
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

class _TilawaVideoPageState extends State<TilawaVideoPage> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final controller =
        VideoPlayerController.networkUrl(Uri.parse(widget.video.url));
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
        _error = null;
      });
      await controller.play();
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'مش قادر يشغّل التلاوة دلوقتي. اتأكد من الاتصال وجرّب تاني.';
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final controller = _controller;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: Text('سورة ${widget.video.surahName}')),
      body: Column(
        children: [
          Container(
            color: Colors.black,
            width: double.infinity,
            child: AspectRatio(
              aspectRatio: controller != null && controller.value.isInitialized
                  ? controller.value.aspectRatio
                  : 16 / 9,
              child: _body(colors, controller),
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
          const Spacer(),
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
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              color: colors.surface,
            ),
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

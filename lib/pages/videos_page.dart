import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/pages/tilawa_video_page.dart';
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

// التلاوات المرئية: ١١٤ سورة بترتيب المصحف، وروابط الأرشيف العام.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/video_lectures.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

Widget host(Widget child) => MaterialApp(
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: child,
    );

void main() {
  test('١١٤ سورة، الترقيم متصل، وكل رابط من الأرشيف ومرخّص', () {
    expect(tilawaVideos.length, 114);
    for (var index = 0; index < tilawaVideos.length; index++) {
      final video = tilawaVideos[index];
      expect(video.surahNumber, index + 1);
      expect(video.surahName.trim(), isNotEmpty);
      expect(video.url, startsWith('https://archive.org/download/'));
      expect(video.url, contains('QariAbdulKabirHadidi_Suwar_Video'));
      expect(video.seconds, greaterThan(0));
    }
    expect(tilawaVideoLicence, 'Public Domain Mark 1.0');
  });

}

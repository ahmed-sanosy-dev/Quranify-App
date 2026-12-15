// الودجت بيتبع الثيم المختار: المعرّفات في Kotlin لازم تطابق معرّفات Dart،
// ولون خلفية كل ثيم في drawable لازم يكون نفس bg.surface بالحرف.
//
// ١٥ ديسمبر ٢٠٢٦: بدل ما نعتمد على صورة من جهاز، الاختبار بيقرا الملفات
// نفسها: لو معرّف اتغيّر في مكان واحد بس، أو لون خلفية اختلف، بيفشل.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/app_themes.dart';

void main() {
  final provider = File(
      'android/app/src/main/kotlin/com/tarteel/app/TarteelWidgetProvider.kt');

  test('كل معرّف ثيم ليه فرع في provider الودجت', () {
    final source = provider.readAsStringSync();
    for (final theme in kTarteelThemeSet) {
      expect(source.contains('"${theme.id}"'), isTrue,
          reason: 'المعرّف ${theme.id} مش موجود في TarteelWidgetProvider');
    }
  });

  test('خلفية الودجت = bg.surface بالحرف لكل ثيم', () {
    const drawables = <String, String>{
      'mihrab_night': 'widget_background_mihrab_night.xml',
      'parchment': 'widget_background_parchment.xml',
      'nile': 'widget_background_nile.xml',
      'abbasid': 'widget_background_abbasid.xml',
    };
    for (final theme in kTarteelThemeSet) {
      final file =
          File('android/app/src/main/res/drawable/${drawables[theme.id]}');
      expect(file.existsSync(), isTrue, reason: theme.id);
      final xml = file.readAsStringSync().toUpperCase();
      final surface = theme.palette.surface.toARGB32();
      final hex = '#${(surface & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
          .toUpperCase();
      expect(xml.contains(hex), isTrue,
          reason: '${theme.id}: الخلفية لازم تكون $hex');
    }
  });
}

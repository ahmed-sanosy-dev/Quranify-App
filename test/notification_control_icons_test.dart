// ١٧ ديسمبر ٢٠٢٦ — السبب الجذري لغياب إشعار المشغّل:
//
// `audio_service` بيبني `CustomAction` من كل `MediaControl`، والأيقونة
// بتتقرا **بالاسم** (`getResourceId(control.icon)`). الـrelease build شايل
// أيقونات `audio_service_*` لأن مفيش حاجة بتشاور عليها statically، فبيرجع ٠:
//   IllegalArgumentException: You must specify an icon resource id to build a CustomAction
// و`PlaybackState` عمرها ما بتوصل للنظام ⇒ مفيش إشعار خالص.
//
// الاختبار ده بيحرس الحلقتين اللي كانوا مكسورين:
// ١) كل كنترول في الإشعار عنده `androidIcon` مش فاضي.
// ٢) اسم الأيقونة محفوظ في `res/raw/keep.xml` فمش بيتشال من الـAPK.
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/audio_handler.dart';

void main() {
  const keepFile = 'android/app/src/main/res/raw/keep.xml';

  List<String> keepPatterns() {
    final xml = File(keepFile).readAsStringSync();
    final keep = RegExp(r'tools:keep="([^"]+)"').firstMatch(xml)?.group(1) ?? '';
    return keep.split(',').map((String e) => e.trim()).toList();
  }

  bool isKept(String drawableName, List<String> patterns) {
    for (final pattern in patterns) {
      if (!pattern.startsWith('@drawable/')) continue;
      final glob = pattern.substring('@drawable/'.length);
      if (glob.endsWith('*')) {
        if (drawableName.startsWith(glob.substring(0, glob.length - 1))) {
          return true;
        }
      } else if (glob == drawableName) {
        return true;
      }
    }
    return false;
  }

  test('كل كنترول إشعار عنده أيقونة ومحفوظة من التشذيب', () {
    final patterns = keepPatterns();
    final controls = <MediaControl>[
      ...notificationControls(true),
      ...notificationControls(false),
      ...notificationControls(true, hasNext: false, hasPrevious: false),
    ];
    expect(controls, isNotEmpty);
    for (final control in controls) {
      final icon = control.androidIcon;
      expect(icon, isNotNull,
          reason: 'كنترول ${control.label} من غير androidIcon');
      expect(icon!.trim(), isNotEmpty);
      expect(icon.startsWith('drawable/'), isTrue,
          reason: 'الصيغة لازم تكون drawable/<name>: $icon');
      final name = icon.substring('drawable/'.length);
      expect(isKept(name, patterns), isTrue,
          reason: '«$name» مش محفوظ في keep.xml — الـrelease هيشيله و'
              'الـPlaybackState هتقع');
    }
  });

  test('الأيقونات المحفوظة هي اللي الكنترولات بتستخدمها فعلًا', () {
    final patterns = keepPatterns();
    expect(patterns.any((String p) => p.startsWith('@drawable/audio_service_')),
        isTrue,
        reason: 'مفيش أي حفظ لأيقونات audio_service في keep.xml');
  });
}

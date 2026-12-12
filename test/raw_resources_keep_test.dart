// موارد res/raw بتتقرأ بالاسم كنص، فمن غير keep.xml الـrelease بيشيلها
// (اتأكدنا من ده في APK test9: مفيش res/raw جواه خالص).
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/prayer_times.dart';

void main() {
  test('كل صوت في القائمة اسمه في keep.xml', () {
    final keep = File('android/app/src/main/res/raw/keep.xml');
    expect(keep.existsSync(), isTrue,
        reason: 'من غير keep.xml الأصوات بتتشال من الـAPK');
    final text = keep.readAsStringSync();
    for (final sound in PrayerSound.values) {
      expect(text, contains('@raw/${sound.resource}'),
          reason: '${sound.resource} مش محفوظ ⇒ صمت على الجهاز');
    }
  });
}

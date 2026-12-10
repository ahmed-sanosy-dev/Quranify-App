// عيب ١ (١٠ ديسمبر ٢٠٢٦): الأربعة الأصلية رجعت، والأربعة CC0 اتضافوا كأصوات
// إضافية — فالقائمة ٨ أصوات + «بدون صوت»، وكل صوت له ملف موجود فعلًا.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/sounds.dart';

void main() {
  test('القائمة فيها بدون صوت + ٨ أصوات', () {
    expect(sounds.length, 9);
    expect(sounds.keys.first, 'empty');
    for (final key in <String>[
      'rain',
      'beach',
      'fire',
      'birds',
      'rain_cc0',
      'beach_cc0',
      'fire_cc0',
      'birds_cc0',
    ]) {
      expect(sounds.containsKey(key), isTrue, reason: key);
      expect(soundLabels[key], isNotNull, reason: key);
    }
  });

  test('كل صوت في القائمة له ملف mp3 موجود', () {
    for (final key in sounds.keys.where((k) => k != 'empty')) {
      final file = File('assets/audio/$key.mp3');
      expect(file.existsSync(), isTrue, reason: 'assets/audio/$key.mp3');
      expect(file.lengthSync(), greaterThan(10000), reason: key);
    }
  });
}

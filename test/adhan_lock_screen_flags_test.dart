// شاشة الأذان لازم تبان والتليفون مقفول، ومن غير ما نوقّظ شاشة كل فتحة.
//
// الكود نفسه Kotlin (MainActivity)، ومفيش بناء أندرويد هنا، فالاختبار بيحرس
// وجود السطور وشرطها بدل ما يدّعي إنه قاسها على جهاز.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File(
    'android/app/src/main/kotlin/com/tarteel/app/MainActivity.kt',
  ).readAsStringSync();

  test('الأعلام موجودة ومربوطة بشرط إشعار الأذان', () {
    expect(source.contains('setShowWhenLocked(true)'), isTrue);
    expect(source.contains('setTurnScreenOn(true)'), isTrue);
    expect(source.contains('KEY_ADHAN'), isTrue);
    expect(source.contains('getBooleanExtra(KEY_ADHAN, false)'), isTrue);
  });

  test('فيها مسار قديم لأندرويد أقل من ٢٧', () {
    expect(source.contains('FLAG_SHOW_WHEN_LOCKED'), isTrue);
    expect(source.contains('FLAG_TURN_SCREEN_ON'), isTrue);
    expect(source.contains('Build.VERSION_CODES.O_MR1'), isTrue);
  });

  test('الأعلام ما بتتنفذش من غير علم الأذان', () {
    // السطور جوه دالة بترجع بدري لو العلم مش موجود.
    final fn = source.substring(source.indexOf('applyAdhanLockScreenFlags'));
    expect(fn.contains('if (!fromAdhan) return'), isTrue);
  });
}

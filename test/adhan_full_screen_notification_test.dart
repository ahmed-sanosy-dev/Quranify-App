// إشعار الأذان: شاشة كاملة + أهمية عالية + ما بيتشالش بالسحب.
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway_io.dart';

void main() {
  test('إشعار الأذان بيطلب شاشة كاملة وبيفضل شغال', () {
    final details = adhanNotificationDetails('adhan_makkah');
    final android = details.android!;

    expect(android.fullScreenIntent, isTrue,
        reason: 'بدون fullScreenIntent الشاشة ما بتطلعش');
    expect(android.category, AndroidNotificationCategory.alarm);
    expect(android.ongoing, isTrue);
    expect(android.autoCancel, isFalse);
    expect(android.importance, Importance.high);
    expect(android.priority, Priority.high);
    expect(android.channelId, 'adhan_makkah');

    // زر إيقاف واحد من غير فتح التطبيق.
    final actions = android.actions!;
    // ١٥ ديسمبر ٢٠٢٦: المسار الكامل من الدرج = إيقاف الأذان + فتح شاشة الأذان.
    expect(actions.length, 2);
    final stop = actions.firstWhere((action) => action.id == 'stop');
    expect(stop.showsUserInterface, isFalse);
    expect(stop.cancelNotification, isTrue);
    expect(actions.map((action) => action.id), contains('open'));
  });

  test('المانيفست بيعلن USE_FULL_SCREEN_INTENT', () {
    final manifest =
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(
        manifest.contains('android.permission.USE_FULL_SCREEN_INTENT'), isTrue,
        reason: 'الحزمة مش بتعلن الإذن، فلازم التطبيق يعلنه');
  });
}

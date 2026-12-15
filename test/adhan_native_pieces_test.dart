// حراسة القطع الأصلية لتشغيل الأذان (Kotlin + المانيفست).
//
// مفيش بناء أندرويد هنا، فالاختبار بيحرس وجود العقد المتفق عليه في المصدر:
// الخدمة بنوع mediaPlayback، الصوت على ستريم المنبّه، الإيقاف عند النهاية،
// إيقاف عند سحب الإشعار، وإلغاء الإشعار — بدل ما يدّعي إنه قاسها على جهاز.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final manifest =
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final service = File(
    'android/app/src/main/kotlin/com/tarteel/app/AdhanPlaybackService.kt',
  ).readAsStringSync();
  final receiver = File(
    'android/app/src/main/kotlin/com/tarteel/app/AdhanAlarmReceiver.kt',
  ).readAsStringSync();
  final alarms = File(
    'android/app/src/main/kotlin/com/tarteel/app/AdhanAlarms.kt',
  ).readAsStringSync();

  test('الخدمة معلنة بنوع mediaPlayback والمستقبِل غير مُصدَّر', () {
    expect(manifest.contains('com.tarteel.app.AdhanPlaybackService'), isTrue);
    expect(
      manifest.contains('android:foregroundServiceType="mediaPlayback"'),
      isTrue,
    );
    expect(manifest.contains('com.tarteel.app.AdhanAlarmReceiver'), isTrue);
    // المستقبِل مش مُصدَّر: محدش من برّه التطبيق يقدر يشغّله.
    final receiverBlock = manifest.substring(
      manifest.indexOf('com.tarteel.app.AdhanAlarmReceiver') - 200,
      manifest.indexOf('com.tarteel.app.AdhanAlarmReceiver') + 200,
    );
    expect(receiverBlock.contains('android:exported="false"'), isTrue);
  });

  test('الصوت على ستريم المنبّه مش الوسائط', () {
    expect(service.contains('AudioAttributes.USAGE_ALARM'), isTrue);
    expect(
        service.contains('AudioAttributes.CONTENT_TYPE_SONIFICATION'), isTrue);
    expect(service.contains('AudioAttributes.USAGE_MEDIA'), isFalse);
  });

  test('نهاية الأذان وسحب الإشعار بيوقفوا الخدمة', () {
    // نهاية الملف.
    expect(service.contains('setOnCompletionListener'), isTrue);
    expect(service.contains('stopSelf()'), isTrue);
    // سحب الإشعار = إيقاف الصوت (إشعار مختفي وصوت شغال = عطل).
    expect(service.contains('setDeleteIntent'), isTrue);
    expect(service.contains('stopForeground(STOP_FOREGROUND_REMOVE)'), isTrue);
  });

  test('الإشعار أصلي: MediaStyle + MediaSession وبلا صوت قناة', () {
    expect(service.contains('MediaStyle()'), isTrue);
    expect(service.contains('MediaSessionCompat'), isTrue);
    expect(service.contains('NotificationManager.IMPORTANCE_LOW'), isTrue);
    expect(service.contains('setSound(null, null)'), isTrue);
  });

  test('الجدولة على AlarmManager بمُنبّه دقيق مع بديل غير دقيق', () {
    expect(alarms.contains('setExactAndAllowWhileIdle'), isTrue);
    expect(alarms.contains('setAndAllowWhileIdle'), isTrue);
    expect(alarms.contains('canScheduleExactAlarms'), isTrue);
    // USE_EXACT_ALARM محصورة على تطبيقات المنبّه والساعة: ممنوعة عندنا.
    expect(manifest.contains('USE_EXACT_ALARM'), isFalse);
    expect(manifest.contains('SCHEDULE_EXACT_ALARM'), isTrue);
  });

  test('المستقبِل بيبدأ الخدمة، ولو النظام منعه بيعرض مسار بديل', () {
    expect(receiver.contains('AdhanPlaybackService.start(context, resource)'),
        isTrue);
    // ١٥ ديسمبر ٢٠٢٦: قيد بدء الخدمات من الخلفية بيرمي Throwable مش Exception،
    // والقناة بقت صامتة فبلع الخطأ = أذان ضايع. بقى فيه إشعار بديل.
    expect(receiver.contains('catch (error: Throwable)'), isTrue);
    expect(receiver.contains('AdhanFallbackNotification.show'), isTrue);
  });
}

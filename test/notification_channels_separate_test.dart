// قنوات الإشعارات منفصلة: كل نوع له قناته وأهميته وصوته.
//
// قبل كده التنزيلات كانت بتستخدم قناة التذكيرات وصوتها، فالمستخدم ما كانش
// يقدر يقفل إشعار تنزيل من غير ما يقفل تذكير الورد.
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/notifications/notification_gateway_io.dart';

void main() {
  test('التذكيرات والتنزيلات والأذان على تلات قنوات مختلفة', () {
    final reminder = reminderNotificationDetails().android!;
    final download = downloadFinishedDetails().android!;
    final adhan = adhanNotificationDetails('adhan_makkah').android!;

    final ids = <String>{
      reminder.channelId,
      download.channelId,
      adhan.channelId,
    };
    expect(ids.length, 3, reason: 'قنوات مشتركة تمنع التحكم المنفصل');
  });

  test('التنزيل هادي والتذكير والأذان عاليين', () {
    final reminder = reminderNotificationDetails().android!;
    final download = downloadFinishedDetails().android!;
    final adhan = adhanNotificationDetails('adhan_makkah').android!;

    expect(download.importance, Importance.defaultImportance);
    expect(download.playSound, isFalse);
    expect(download.enableVibration, isFalse);

    expect(reminder.importance, Importance.high);
    expect(adhan.importance, Importance.high);
    // ١٥ ديسمبر ٢٠٢٦: الصوت ملك خدمة الأذان (USAGE_ALARM). الإشعار نفسه بلا
    // صوت، وإلا النظام بيرنّ نغمته جنب الأذان (قياس المحاكي: ٩ ثواني نغمة).
    expect(adhan.playSound, isFalse);
    expect(adhan.sound, isNull);
    expect(adhan.category, AndroidNotificationCategory.alarm);
  });

  test('قناة التنزيلات معرّفها ثابت ومفهوم', () {
    expect(LocalNotificationGateway.downloadChannelId, 'downloads');
    expect(LocalNotificationGateway.reminderChannelId, 'reminder');
  });
}

import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_settings.dart';

/// يربط إعدادات تذكير الورد بالإشعار المحلي (FR-31).
///
/// قواعد مسجّلة: التذكير لا يُرسل أثناء جلسة إنصات، والإذن يُطلب من المستخدم
/// عند التفعيل لا عند أول تشغيل للتطبيق.
class ReminderScheduler {
  ReminderScheduler({required this.settings, required this.gateway});

  final ReminderSettings settings;
  final NotificationGateway gateway;

  static const String notificationTitle = 'ورد القرآن';
  static const String notificationBody =
      'وقت وردك اليومي. افتح ترتيل واقرأ صفحتك.';

  /// يطلب الإذن ثم يفعّل التذكير. يرجع false لو المستخدم رفض الإذن.
  Future<bool> enable() async {
    final granted = await gateway.requestPermission();
    if (!granted) {
      await settings.setEnabled(false);
      return false;
    }
    await settings.setEnabled(true);
    await sync();
    return true;
  }

  Future<void> disable() async {
    await settings.setEnabled(false);
    await gateway.cancel(kReminderNotificationId);
  }

  /// يطبّق الحالة الحالية: يجدول التذكير أو يلغيه.
  ///
  /// [isListening] صحيح أثناء جلسة إنصات، فالتذكير يُلغى ولا يقطع الجلسة،
  /// ويعود بنداء [sync] التالي بعد انتهائها.
  Future<void> sync({bool isListening = false}) async {
    if (!settings.enabled || isListening) {
      await gateway.cancel(kReminderNotificationId);
      return;
    }
    await gateway.scheduleDaily(
      hour: settings.hour,
      minute: settings.minute,
      title: notificationTitle,
      body: notificationBody,
    );
  }

  /// تغيير الوقت من الإعدادات ثم إعادة الجدولة.
  Future<void> setTime({required int hour, required int minute}) async {
    await settings.setTime(hour: hour, minute: minute);
    await sync();
  }
}

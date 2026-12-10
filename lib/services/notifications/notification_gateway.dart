import 'notification_gateway_stub.dart'
    if (dart.library.io) 'notification_gateway_io.dart' as platform;

/// بوابة الإشعارات المحلية (FR-31).
///
/// الواجهة هنا نقية حتى تُختبَر السياسة بلا حزمة إشعارات، والتنفيذ الحقيقي في
/// `notification_gateway_io.dart` ولا يُستورد على الويب إطلاقًا.
abstract class NotificationGateway {
  Future<void> initialize();

  /// إذن المستخدم (أندرويد ١٣ وما بعده). ترجع true لو الإشعارات مسموحة.
  Future<bool> requestPermission();

  /// تذكير يومي في ساعة ودقيقة محددتين بالتوقيت المحلي للجهاز.
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  });

  /// يلغي كل تذكير مجدول.
  Future<void> cancelAll();
}

/// ينشئ البوابة المناسبة للمنصة: تنفيذ حقيقي على أندرويد/iOS، ولا شيء على الويب.
NotificationGateway createNotificationGateway() =>
    platform.createPlatformNotificationGateway();

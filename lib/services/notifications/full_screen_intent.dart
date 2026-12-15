import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// إذن «الشاشة الكاملة» اللي بيسمح لشاشة الأذان تطلع والتليفون مقفول.
///
/// أندرويد ١٤+ بيسحب `USE_FULL_SCREEN_INTENT` من التطبيقات اللي مش من نوع
/// المنبّهات، فلازم المستخدم يفعّله من إعدادات النظام. الواجهة هنا عشان
/// الصفحة تتاختبار ببديل بلا منصة.
abstract class FullScreenIntentGate {
  /// يفتح إعدادات النظام ويرجّع هل الإذن اتفعّل بعد الرجوع.
  Future<bool> request();
}

/// التنفيذ الحقيقي عبر حزمة الإشعارات.
class LocalFullScreenIntentGate implements FullScreenIntentGate {
  const LocalFullScreenIntentGate({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin;

  final FlutterLocalNotificationsPlugin? _plugin;

  @override
  Future<bool> request() async {
    if (!Platform.isAndroid) return false;
    final android = (_plugin ?? FlutterLocalNotificationsPlugin())
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestFullScreenIntentPermission();
    return granted ?? false;
  }
}

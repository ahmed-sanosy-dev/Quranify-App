// فتح شاشات إعدادات النظام من داخل التطبيق.
//
// عيب R4-١٠: رسالة رفض إذن الإشعارات كانت بتقول للمستخدم يفتح الإعدادات من
// غير ما تديله طريق. شاشة إعدادات إشعارات تطبيق معيّن محتاجة Intent أندرويد
// مفيش ليه حزمة عامة في المشروع، فالمسار MethodChannel صغير في MainActivity.

import 'package:flutter/services.dart';

class SystemSettings {
  const SystemSettings();

  static const MethodChannel channel = MethodChannel('tarteel/system');

  /// ترجّع true لو شاشة إعدادات إشعارات التطبيق اتفتحت.
  Future<bool> openNotificationSettings() async {
    try {
      final opened =
          await channel.invokeMethod<bool>('openNotificationSettings');
      return opened ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

import 'dart:ui' show IsolateNameServer;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:quran_fi/services/notifications/adhan_commands.dart';

/// معالج أزرار إشعار الأذان في الـbackground isolate.
///
/// شغل خفيف جدًا: بيبعت الأمر على بورت الأذان وخلاص. لو البورت مش موجود
/// (الأذان خلص أو اتوقف) الأمر بيبقى no-op من غير أي استثناء.
@pragma('vm:entry-point')
void adhanActionBackgroundHandler(NotificationResponse response) {
  adhanActionBackgroundHandlerForTest(response.actionId);
}

/// نفس المنطق بلا `NotificationResponse` عشان يتاختبار.
@visibleForTesting
void adhanActionBackgroundHandlerForTest(String? actionId) {
  if (actionId == null) return;
  if (adhanCommandFromActionId(actionId) == null) return;
  try {
    IsolateNameServer.lookupPortByName(kAdhanCommandsPort)?.send(actionId);
  } catch (_) {
    // مفيش بورت = مفيش خدمة شغالة = مفيش حاجة نعملها.
  }
}

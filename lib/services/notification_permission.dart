import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// حالة إذن الإشعارات كما نعرضها للمستخدم.
enum NotificationPermissionState { unknown, granted, denied }

/// نص بانر الرئيسية. `null` معناها مفيش بانر.
///
/// الحالة `unknown` (لسه بنسأل، أو بوابة ما بتنفّذش الفحص) ما بتعرضش بانر،
/// عشان ما يرفّش في وش المستخدم قبل ما نعرف.
String? notificationBannerText(NotificationPermissionState state) =>
    switch (state) {
      NotificationPermissionState.denied =>
        'الإشعارات مقفولة، فمش هيوصلك أذان ولا تذكير.',
      _ => null,
    };

/// يقرا حالة الإذن من البوابة.
///
/// البوابة اللي ما بتنفّذش [NotificationPermissionProbe] (بوابات الاختبارات
/// القديمة والويب) بترجع `unknown` مش `denied`: ما نزعّجش حد بحاجة مش متأكدين
/// منها.
Future<NotificationPermissionState> readNotificationPermission(
    NotificationGateway? gateway) async {
  final probe = gateway is NotificationPermissionProbe
      ? gateway as NotificationPermissionProbe
      : null;
  if (probe == null) return NotificationPermissionState.unknown;
  final enabled = await probe.notificationsEnabled();
  return enabled
      ? NotificationPermissionState.granted
      : NotificationPermissionState.denied;
}

/// يطلب إذن الإشعارات مرة واحدة في عمر التطبيق، عند أول فتح.
///
/// قبل كده الإذن كان بيتطلب بس لما المستخدم يفعّل أذان صلاة، فاللي ما لمسش
/// المواقيت عمره ما شاف الطلب، وكل الإشعارات تفضل صامتة من غير ما يعرف.
class NotificationPermissionGate {
  NotificationPermissionGate({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String askedKey = 'notificationPermissionAsked';

  final Future<SharedPreferences> Function() _prefs;

  /// يرجع true لو الإشعارات مسموحة بعد المحاولة.
  Future<bool> maybeRequest(NotificationGateway gateway) async {
    final state = await readNotificationPermission(gateway);
    if (state == NotificationPermissionState.granted) return true;
    final prefs = await _prefs();
    if (prefs.getBool(askedKey) == true) return false;
    await prefs.setBool(askedKey, true);
    return gateway.requestPermission();
  }
}

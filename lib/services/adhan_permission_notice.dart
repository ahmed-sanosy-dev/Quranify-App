import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// سطر «الأذان شغال، بس ممكن يتأخر» لما إذن المنبّهات الدقيقة مرفوض.
///
/// القرار (٢٠ ديسمبر ٢٠٢٦): الأذان شغال بمؤقت غير دقيق لما الإذن مرفوض،
/// فالتطبيق بيقول الحقيقة بهدوء في سطر واحد. مرة واحدة بس: لو شافه وسابه،
/// ما يتكررش عليه لحد ما يلمس
/// إعداد الأذان تاني. ومش بيتعرض أصلًا لو مفيش صلاة مفعّلة.
class AdhanPermissionNotice {
  const AdhanPermissionNotice._();

  /// السطر نفسه في كل مكان: الحقيقة وباب الخروج.
  static const String line =
      'الأذان شغال، بس ممكن يتأخر شوية لأن صلاحية المنبّهات الدقيقة مقفولة.';
  static const String action = 'اسمح بالمنبّهات الدقيقة';

  static const String seenKey = 'adhanExactNoticeSeen';

  /// هل الحالة قايمة؟ (الأذان مفعّل لصلاة واحدة على الأقل والإذن مرفوض)
  static Future<bool> applies({
    required PrayerSettings settings,
    required NotificationGateway? gateway,
  }) async {
    if (settings.enabled.isEmpty) return false;
    if (gateway == null) return false;
    return !await gateway.canScheduleExact();
  }

  /// هل لازم نعرض التنبيه دلوقتي؟ (الحالة قايمة والمستخدم ما شافهاش)
  static Future<bool> shouldShow({
    required PrayerSettings settings,
    required NotificationGateway? gateway,
    Future<SharedPreferences> Function()? prefs,
  }) async {
    if (!await applies(settings: settings, gateway: gateway)) return false;
    final store = await (prefs ?? SharedPreferences.getInstance)();
    return !(store.getBool(seenKey) ?? false);
  }

  /// المستخدم شاف التنبيه وسابه: ما يتكررش عليه.
  static Future<void> markSeen({
    Future<SharedPreferences> Function()? prefs,
  }) async {
    final store = await (prefs ?? SharedPreferences.getInstance)();
    await store.setBool(seenKey, true);
  }

  /// المستخدم لمس إعداد الأذان: الحالة اتغيّرت، فالتنبيه مسموح تاني.
  static Future<void> reset({
    Future<SharedPreferences> Function()? prefs,
  }) async {
    final store = await (prefs ?? SharedPreferences.getInstance)();
    await store.remove(seenKey);
  }
}

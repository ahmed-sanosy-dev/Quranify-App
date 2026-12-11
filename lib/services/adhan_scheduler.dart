import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';

/// يجدول تنبيه الأذان للصلوات المفعّلة (م٢).
///
/// المواقيت بتتغيّر كل يوم، فبنجدول الأيام الجاية (٣ أيام) ونعيد الجدولة كل ما
/// الشاشة تفتح أو الإعدادات تتغيّر. كل صلاة بتاخد معرّفًا ثابتًا لكل يوم حتى
/// ما تتراكمش الإشعارات ولا تتصادم مع تذكيرات ت٦.
class AdhanScheduler {
  AdhanScheduler({required this.settings, required this.gateway});

  final PrayerSettings settings;
  final NotificationGateway gateway;

  static const int idBase = 5100;

  /// عدد الأيام اللي بنجدولها مقدمًا.
  ///
  /// R3-٢ (١١ ديسمبر ٢٠٢٦): كانت ٣ أيام، فلو المستخدم ما فتحش التطبيق ٣ أيام
  /// الأذان يقف. بقت ٧ أيام، ومعه إعادة جدولة عند كل فتح للتطبيق.
  static const int daysAhead = 7;

  int idFor(DateTime day, PrayerName name) =>
      idBase + day.day * 10 + name.index;

  /// يلغي تنبيهات الأيام القادمة ثم يجدول المفعّل فقط.
  Future<int> sync({DateTime? now}) async {
    final current = now ?? DateTime.now();
    var scheduled = 0;
    for (var offset = 0; offset < daysAhead; offset++) {
      final day = current.add(Duration(days: offset));
      final times = PrayerCalculator.timesFor(
        city: settings.city,
        date: day,
        method: settings.method,
        madhab: settings.madhab,
      );
      for (final name in PrayerName.values) {
        final id = idFor(day, name);
        final at = times[name]!;
        if (settings.enabled.contains(name) && at.isAfter(current)) {
          await gateway.scheduleAt(
            id: id,
            at: at,
            title: 'أذان ${name.arabic}',
            body: '${name.arabic} · ${PrayerCalculator.label(at)}',
            soundResource: settings.sound.resource,
          );
          scheduled++;
        } else {
          await gateway.cancel(id);
        }
      }
    }
    return scheduled;
  }
}

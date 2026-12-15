import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';

/// يجدول تنبيه الأذان للصلوات المفعّلة (م٢).
///
/// المواقيت بتتغيّر كل يوم، فبنجدول الأيام الجاية (٣ أيام) ونعيد الجدولة كل ما
/// الشاشة تفتح أو الإعدادات تتغيّر. كل صلاة بتاخد معرّفًا ثابتًا لكل يوم حتى
/// ما تتراكمش الإشعارات ولا تتصادم مع تذكيرات ت٦.
class AdhanScheduler {
  AdhanScheduler({required this.settings, required this.gateway, this.alarms});

  final PrayerSettings settings;
  final NotificationGateway gateway;

  /// منبّهات الخدمة الأصلية. لو null (منصة قديمة/اختبار) بنكتفي بالإشعار.
  final AdhanAlarms? alarms;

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
    // القناة بتتعمل عند أول عرض إشعار مش عند الجدولة، فالمستخدم اللي بيفعّل
    // الأذان ما بيلاقيش قناته في إعدادات أندرويد يظبط صوتها منها. بننشئها
    // صريح أول ما يبقى فيه صلاة مفعّلة.
    final creator = gateway is NotificationChannelCreator
        ? gateway as NotificationChannelCreator
        : null;
    if (settings.enabled.isNotEmpty) {
      await creator?.ensureAdhanChannel(settings.sound.resource);
    }
    var scheduled = 0;
    for (var offset = 0; offset < daysAhead; offset++) {
      final day = current.add(Duration(days: offset));
      // R3-١: المواقيت على إحداثيات «موقعي» لو المستخدم حددها.
      final times = settings.timesFor(day);
      for (final name in PrayerName.values) {
        final id = idFor(day, name);
        final at = times[name]!;
        if (settings.enabled.contains(name) && at.isAfter(current)) {
          // منبّه أصلي بيشغّل خدمة الأذان والتطبيق مقفول — للأصوات المسجّلة بس.
          // النغمة القصيرة مش محتاجة خدمة، والإشعار كفاية لها.
          if (settings.sound.adhan) {
            // صوت أذان مسجّل: **المنبّه الأصلي بس**. الخدمة هي اللي بتشغّل
            // الصوت وبتعرض الإشعار (بأزراره وسطر وقته). لو جدولنا إشعار
            // كمان، المستخدم بيشوف إشعارين وسمع صوتين (مقاس ١٥ ديسمبر).
            if (alarms == null) {
              // مفيش منبّه أصلي في هذا التشغيل: الإشعار هو الاحتياطي الوحيد،
              // فبنسجّله بدل ما الأذان يضيع.
              await gateway.scheduleAt(
                id: id,
                at: at,
                title: 'أذان ${name.arabic}',
                body: '${name.arabic} · ${PrayerCalculator.label(at)}',
                soundResource: settings.sound.resource,
              );
            } else {
              await alarms!.schedule(
                id: id,
                at: at,
                rawResource: settings.sound.resource,
              );
              // إلغاء أي إشعار مجدول قديم لنفس المعرّف من نسخة سابقة.
              await gateway.cancel(id);
            }
          } else {
            // نغمة قصيرة: مفيش خدمة ولا منبّه أصلي، الإشعار كفاية.
            await alarms?.cancel(id);
            await gateway.scheduleAt(
              id: id,
              at: at,
              title: 'أذان ${name.arabic}',
              body: '${name.arabic} · ${PrayerCalculator.label(at)}',
              soundResource: settings.sound.resource,
            );
          }
          scheduled++;
        } else {
          await alarms?.cancel(id);
          await gateway.cancel(id);
        }
      }
    }
    return scheduled;
  }
}

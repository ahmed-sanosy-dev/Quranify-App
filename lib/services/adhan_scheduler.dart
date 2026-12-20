import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/consts/adhan_credits.dart';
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

  /// منبّهات الخدمة الأصلية. الإذن بيمر عبرها، فهي مش اختيارية في التطبيق:
  /// `service_locator` بيوصلها. غيابها عيب توصيل، مش حالة مستخدم.
  final AdhanAlarms? alarms;

  /// عدد التنبيهات اللي ما اتجدولتش في آخر [sync] لأن إذن المنبّهات الدقيقة
  /// مرفوض (أو لأن [alarms] مش موصول). الشاشة بتقراه عشان تقول للمستخدم.
  int blockedByExact = 0;

  /// عدد المنبّهات اللي اتجدولت **غير دقيقة** في آخر [sync] لأن إذن
  /// المنبّهات الدقيقة مرفوض. الأذان شغال، بس ممكن يتأخر دقايق.
  int inexactScheduled = 0;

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
    // إذن المنبّهات الدقيقة: بيتقاس مرة واحدة قبل الجدولة. مرفوض ⇒ مفيش منبّه
    // أصلي خالص ومفيش نزول صامت لمنبّه غير دقيق: أذان في وقت غلط والمستخدم
    // فاكره في وقته أوعى من مفيش أذان. الشاشة بتقول له يسمح بالإذن.
    final exact = settings.sound.adhan && alarms != null
        ? await alarms!.canScheduleExact()
        : true;
    blockedByExact = 0;
    inexactScheduled = 0;
    if (!exact) {
      // الإذن مرفوض: مسح كامل لكل معرّفات الأذان الممكنة، مش بس اللي في
      // الحلقة — منبّهات من تشغيل سابق بمعرّفات تانية كانت بتفضل مسجّلة
      // (مقاس ١٦ ديسمبر: منبّهين لسه موجودين والإذن مرفوض).
      await alarms?.cancelAll();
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
            final native = alarms;
            if (native == null) {
              // مفيش قناة منبّهات أصلًا (عيب توصيل، مش حالة مستخدم).
              blockedByExact++;
              await gateway.cancel(id);
            } else if (!exact) {
              // إذن المنبّهات الدقيقة مرفوض: قرار ٢٠ ديسمبر ٢٠٢٦ — الأذان
              // يفضل شغال بمؤقت غير دقيق (ممكن يتأخر دقايق) بدل ما يقف
              // خالص، والواجهة بتقول ده في سطر واحد. مفيش رسالة خطأ حمراء.
              final ok = await native.scheduleInexact(
                id: id,
                at: at,
                rawResource: settings.sound.resource,
                prayer: name.arabic,
                recording: kAdhanCredits
                    .firstWhere(
                      (credit) => credit.resource == settings.sound.resource,
                      orElse: () => const AdhanCredit(
                        title: '',
                        body: '',
                        linkLabel: '',
                        url: '',
                      ),
                    )
                    .creditLine,
              );
              await gateway.cancel(id);
              if (ok) {
                inexactScheduled++;
                scheduled++;
              } else {
                blockedByExact++;
              }
            } else {
              final ok = await native.schedule(
                id: id,
                at: at,
                rawResource: settings.sound.resource,
                prayer: name.arabic,
                // اسم التسجيل من جدول الإسناد نفسه، مش نص تاني مكتوب هنا.
                recording: kAdhanCredits
                    .firstWhere(
                      (credit) => credit.resource == settings.sound.resource,
                      orElse: () => const AdhanCredit(
                        title: '',
                        body: '',
                        linkLabel: '',
                        url: '',
                      ),
                    )
                    .creditLine,
              );
              if (!ok) blockedByExact++;
              // إلغاء أي إشعار مجدول قديم لنفس المعرّف من نسخة سابقة.
              await gateway.cancel(id);
              if (ok) scheduled++;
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
            scheduled++;
          }
        } else {
          await alarms?.cancel(id);
          await gateway.cancel(id);
        }
      }
    }
    return scheduled;
  }
}

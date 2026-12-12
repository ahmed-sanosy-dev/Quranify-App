import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/service_locator.dart';

/// إعادة جدولة تذكيرات المناسبات الهجرية عند كل فتح للتطبيق.
///
/// عيب R4-٣ (١١ ديسمبر ٢٠٢٦): تذكيرات المناسبات (الأيام البيض/رمضان/عاشوراء)
/// بتُجدول مرة واحدة بـ`scheduleAt`، ومفيش أي نداء لإعادة الجدولة عند فتح
/// التطبيق. فبعد أول مرة تطلع، بتختفي للأبد.
///
/// هنا بنعيد جدولتها عند كل فتح. **مش بنستخدم `syncAll`** لأنها بتبدأ
/// بـ`gateway.cancelAll()` اللي بيمسح كل الإشعارات المجدولة ومنها الأذان —
/// كانت هتبقى إصلاح عيب بخلق عيب أكبر. بنعيد جدولة العناصر الهجرية المفعّلة
/// بس، وكل واحدة بتستبدل معرّفاتها هي.
/// R3-٢: إعادة جدولة الأذان عند كل فتح، زي تذكيرات المناسبات.
///
/// النافذة ٧ أيام؛ لو التطبيق اتفتح خلالهم الأيام الجاية بتتجدد، فالأذان ما
/// بيقفش لو المستخدم ما فتحش التطبيق أيام.
Future<void> resyncAdhanOnStartup({
  AdhanScheduler? scheduler,
  DateTime? now,
}) async {
  try {
    final adhan = scheduler ??
        (getIt.isRegistered<AdhanScheduler>() ? getIt<AdhanScheduler>() : null);
    await adhan?.sync(now: now);
  } catch (_) {
    // فشل الجدولة ما يمنعش فتح التطبيق.
  }
}

Future<void> resyncHijriRemindersOnStartup({
  ReminderPlanner? planner,
  ReminderPlan? plan,
  DateTime? now,
}) async {
  try {
    final reminderPlan = plan ?? getIt<ReminderPlan>();
    final reminderPlanner = planner ?? getIt<ReminderPlanner>();
    await reminderPlan.load();
    for (final item in reminderPlan.enabledItems) {
      if (!item.isHijriBased) continue;
      await reminderPlanner.scheduleHijri(item, now: now);
    }
  } catch (_) {
    // فشل الجدولة ما يمنعش فتح التطبيق.
  }
}

/// (٤) تذكير الورد اليومي: إعادة جدولته عند كل فتح للتطبيق.
///
/// الإعداد محفوظ في `ReminderSettings`، والتذكير نفسه ما كانش بيتجدول أبدًا
/// (الكود موجود ومحدش بينده عليه). هنا بنقراه وبنطبّقه في كل فتح، فالتذكير
/// بيفضل شغال بعد إعادة تشغيل الجهاز أو تحديث التطبيق.
Future<void> resyncWirdReminderOnStartup({
  ReminderScheduler? scheduler,
}) async {
  try {
    final wird = scheduler ??
        (getIt.isRegistered<ReminderScheduler>()
            ? getIt<ReminderScheduler>()
            : null);
    if (wird == null) return;
    await wird.settings.load();
    await wird.sync();
  } catch (_) {
    // فشل الجدولة ما يمنعش فتح التطبيق.
  }
}

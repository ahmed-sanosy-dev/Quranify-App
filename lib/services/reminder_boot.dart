import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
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

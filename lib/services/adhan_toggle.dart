import 'package:quran_fi/services/adhan_permission_notice.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/prayer_times.dart';

/// تشغيل/إيقاف أذان صلاة — **مسار واحد** لكل مكان فيه المفتاح.
///
/// ١٧ ديسمبر ٢٠٢٦: المفتاح بقى بيظهر في مكانين (شاشة المواقيت والإعدادات).
/// لو كل شاشة كتبت التسلسل بنفسها، تبقى نسختين من الحقيقة: واحدة بتعمل
/// reset للإشعار المسموح مرة واحدة والتانية لأ، أو واحدة بتحدّث الودجت
/// والتانية بتنسى. الدالة دي هي المسار، والشاشتين بتناديها.
///
/// المسؤوليات اللي **مش** هنا: طلب إذن الإشعارات وسؤال المستخدم — دي واجهة،
/// وكل شاشة بتعملها في سياقها.
Future<void> applyAdhanToggle({
  required PrayerSettings settings,
  required PrayerName name,
  required bool value,
  AdhanScheduler? scheduler,
  DateTime? now,
}) async {
  await settings.setEnabled(name, value);
  // المستخدم لمس إعداد الأذان ⇒ التنبيه المسموح مرة واحدة بيرجع مسموح.
  await AdhanPermissionNotice.reset();
  final moment = now ?? DateTime.now();
  // الودجت بياخد نفس البيانات بعد أي تغيير، ما يفضلش على مواقيت قديمة.
  await publishWidgetPrayer(settings: settings, now: moment);
  await scheduler?.sync(now: moment);
}

import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_plan.dart';

/// يربط خطة التذكيرات (ت٦) بالإشعارات المحلية.
///
/// كل تذكير مفعّل ياخد معرّفًا ثابتًا مشتقًا من ترتيبه في الخطة، فإعادة الجدولة
/// ما تكررش الإشعارات وما تسيبش إشعارات يتيمة. شرط الـPRD: مفيش تذكير أثناء
/// جلسة إنصات، فالجدولة كلها تتأجل لآخر الجلسة.
/// نتيجة تفعيل تذكير من الشاشة.
enum ReminderEnableResult { ok, permissionDenied, conflict, failed }

class ReminderPlanner {
  ReminderPlanner({required this.plan, required this.gateway});

  final ReminderPlan plan;
  final NotificationGateway gateway;

  /// أول معرّف في مساحة معرّفات التذكيرات (كل تذكير بياخد ١٠ أرقام).
  static const int idBase = 4200;

  int gatewayIdFor(ReminderItem item) {
    final index = plan.items.indexWhere((entry) => entry.id == item.id);
    final safeIndex = index < 0 ? 0 : index;
    return idBase + safeIndex * 10;
  }

  /// نتيجة محاولة تفعيل تذكير.
  Future<ReminderEnableResult> enable(String id) async {
    final item = plan.byId(id);
    if (item == null) return ReminderEnableResult.failed;
    final granted = await gateway.requestPermission();
    if (!granted) return ReminderEnableResult.permissionDenied;
    final activated = await plan.toggle(id, true);
    if (!activated) return ReminderEnableResult.conflict;
    await syncAll();
    return ReminderEnableResult.ok;
  }

  Future<void> disable(String id) async {
    final item = plan.byId(id);
    if (item == null) return;
    await plan.toggle(id, false);
    await gateway.cancel(gatewayIdFor(item));
  }

  /// بيرجع false لو الوقت الجديد بيتعارض مع تذكير مفعّل بنفس الهدف.
  Future<bool> setTime(String id,
      {required int hour, required int minute}) async {
    final ok = await plan.setTime(id, hour: hour, minute: minute);
    if (ok) await syncAll();
    return ok;
  }

  Future<void> addCustom({
    required String title,
    String body = '',
    required int hour,
    required int minute,
    Set<int> weekdays = const <int>{},
  }) async {
    final added = await plan.addCustom(
      title: title,
      body: body,
      hour: hour,
      minute: minute,
      weekdays: weekdays,
    );
    if (added) await syncAll();
  }

  Future<void> remove(String id) async {
    final item = plan.byId(id);
    if (item == null || !item.isCustom) return;
    await gateway.cancel(gatewayIdFor(item));
    await plan.remove(id);
    await syncAll();
  }

  /// يطبّق الخطة كلها على الإشعارات: يلغي كل التذكيرات ثم يجدول المفعّل فقط.
  Future<void> syncAll({bool isListening = false}) async {
    await gateway.cancelAll();
    if (isListening) return;
    for (final item in plan.enabledItems) {
      await gateway.scheduleWeekly(
        id: gatewayIdFor(item),
        hour: item.hour,
        minute: item.minute,
        title: item.title,
        body: item.body,
        weekdays: item.weekdays,
      );
    }
  }
}

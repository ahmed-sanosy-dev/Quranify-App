import 'package:quran_fi/services/hijri_date.dart';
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

  /// كل معرّفات الإشعارات اللي بيستخدمها التذكير. الأيام البيض بتاخد تلاتة
  /// (١٣ و١٤ و١٥)، وغيرها معرّف واحد.
  /// كل معرّفات الإشعارات اللي ممكن يكون التذكير مسجّل بيها.
  ///
  /// عيب R4 (١١ ديسمبر ٢٠٢٦): التذكير الأسبوعي بيتسجل في أندرويد بمعرّف لكل
  /// يوم (`base + رقم اليوم`، ١..٧)، لكن `disable()` كانت بتلغي `base` بس،
  /// فالإشعار يفضل مجدول بعد ما المستخدم يقفل التذكير (الكهف اتسجل ٤٢٤٥
  /// والقفل لغى ٤٢٤٠). الأيام البيض بتستخدم base..base+2، فإرجاع
  /// base..base+7 بيغطي كل الحالات، ومسافات المعرّفات بين التذكيرات ١٠
  /// فمفيش تعارض بين تذكير وتاني.
  List<int> gatewayIdsFor(ReminderItem item) {
    final base = gatewayIdFor(item);
    return <int>[for (var offset = 0; offset <= 7; offset++) base + offset];
  }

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
    for (final gatewayId in gatewayIdsFor(item)) {
      await gateway.cancel(gatewayId);
    }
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
  Future<void> syncAll({bool isListening = false, DateTime? now}) async {
    await gateway.cancelAll();
    if (isListening) return;
    for (final item in plan.enabledItems) {
      if (item.isHijriBased) {
        await scheduleHijri(item, now: now);
        continue;
      }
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

  /// تذكيرات المناسبات الهجرية: بنحسب أول موعد قادم بالتاريخ الهجري ونرسله
  /// للجدولة مرة واحدة. الأيام البيض = ١٣ و١٤ و١٥، رمضان = ١ رمضان،
  /// عاشوراء = ١٠ محرم.
  /// نص التذكير، مع تنبيه صريح لو تاريخ الشهر تقديري (لسه ما اتعلنش من دار
  /// الإفتاء). عيب R4 (١١ ديسمبر ٢٠٢٦): المناسبات كانت بتتعرض كأنها مؤكدة.
  String _bodyFor(ReminderItem item, DateTime at) {
    final hijri = HijriDate.fromGregorian(at);
    if (hijri.confirmed) return item.body;
    if (item.body.contains(HijriDate.estimatedNote)) return item.body;
    return '${item.body}\n${HijriDate.estimatedNote}';
  }

  Future<void> scheduleHijri(ReminderItem item, {DateTime? now}) async {
    final current = now ?? DateTime.now();
    switch (item.kind) {
      case ReminderKind.whiteDays:
        final start = HijriDate.nextWhiteDaysStart(
          hour: item.hour,
          minute: item.minute,
          now: current,
        );
        if (start == null) return;
        for (var index = 0; index < 3; index++) {
          final day = DateTime(start.year, start.month, start.day + index,
              item.hour, item.minute);
          // نوقف عند ١٥: بعد كده مش أيام بيض.
          if (HijriDate.fromGregorian(day).day > 15) break;
          await gateway.scheduleAt(
            id: gatewayIdFor(item) + index,
            at: day,
            title: item.title,
            body: _bodyFor(item, day),
          );
        }
        return;
      case ReminderKind.ramadan:
        final at = HijriDate.nextOccurrence(
          month: 9,
          day: 1,
          hour: item.hour,
          minute: item.minute,
          now: current,
        );
        if (at != null) {
          await gateway.scheduleAt(
            id: gatewayIdFor(item),
            at: at,
            title: item.title,
            body: _bodyFor(item, at),
          );
        }
        return;
      case ReminderKind.ashura:
        final at = HijriDate.nextOccurrence(
          month: 1,
          day: 10,
          hour: item.hour,
          minute: item.minute,
          now: current,
        );
        if (at != null) {
          await gateway.scheduleAt(
            id: gatewayIdFor(item),
            at: at,
            title: item.title,
            body: _bodyFor(item, at),
          );
        }
        return;
      default:
        return;
    }
  }
}

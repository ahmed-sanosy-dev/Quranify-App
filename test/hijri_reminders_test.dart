// تذكيرات المناسبات الهجرية: الأيام البيض ورمضان وعاشوراء على نفس نظام
// التذكيرات، لكن بجدولة بالتاريخ الهجري.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_boot.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingGateway implements NotificationGateway {
  final List<({int id, DateTime at, String title})> scheduledAt =
      <({int id, DateTime at, String title})>[];
  final List<int> weekly = <int>[];
  final List<int> cancelled = <int>[];
  final List<String> bodies = <String>[];
  int cancelAllCalls = 0;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {}

  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async {
    weekly.add(id);
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {
    scheduledAt.add((id: id, at: at, title: title));
    bodies.add(body);
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

void main() {
  late _RecordingGateway gateway;
  late ReminderPlan plan;
  late ReminderPlanner planner;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    gateway = _RecordingGateway();
    plan = ReminderPlan();
    await plan.load();
    planner = ReminderPlanner(plan: plan, gateway: gateway);
  });

  test('التذكيرات الجاهزة فيها الأيام البيض ورمضان وعاشوراء', () {
    expect(plan.byId('white_days'), isNotNull);
    expect(plan.byId('ramadan'), isNotNull);
    expect(plan.byId('ashura'), isNotNull);
    expect(plan.byId('white_days')!.isHijriBased, isTrue);
    expect(plan.byId('ramadan')!.isHijriBased, isTrue);
    expect(plan.byId('ashura')!.isHijriBased, isTrue);
    // الافتراضي مقفولة: المستخدم هو اللي يفعّلها.
    expect(plan.byId('white_days')!.enabled, isFalse);
    expect(plan.byId('ramadan')!.enabled, isFalse);
    expect(plan.byId('ashura')!.enabled, isFalse);
  });

  test('الأيام البيض بتجدول ١٣ و١٤ و١٥ بمعرّفات مختلفة', () async {
    final item = plan.byId('white_days')!;
    await planner.scheduleHijri(item, now: DateTime(2026, 12, 10, 12));

    expect(gateway.scheduledAt.length, 3);
    final days = gateway.scheduledAt
        .map((entry) => HijriDate.fromGregorian(entry.at).day)
        .toList();
    expect(days, <int>[13, 14, 15]);
    expect(gateway.scheduledAt.map((entry) => entry.id).toSet().length, 3);
    for (final entry in gateway.scheduledAt) {
      expect(entry.at.hour, item.hour);
      expect(entry.at.isAfter(DateTime(2026, 12, 10, 12)), isTrue);
    }
  });

  test('رمضان بيتجدول على ١ رمضان', () async {
    final item = plan.byId('ramadan')!;
    await planner.scheduleHijri(item, now: DateTime(2026, 12, 10, 12));

    expect(gateway.scheduledAt.length, 1);
    final hijri = HijriDate.fromGregorian(gateway.scheduledAt.single.at);
    expect(hijri.month, 9);
    expect(hijri.day, 1);
  });

  test('عاشوراء بتتجدول على ١٠ محرم', () async {
    final item = plan.byId('ashura')!;
    await planner.scheduleHijri(item, now: DateTime(2026, 12, 10, 12));

    expect(gateway.scheduledAt.length, 1);
    final hijri = HijriDate.fromGregorian(gateway.scheduledAt.single.at);
    expect(hijri.month, 1);
    expect(hijri.day, 10);
  });

  test('syncAll بيروح للتاريخ الهجري للمناسبات وللأسبوعي لباقي التذكيرات',
      () async {
    await plan.toggle('white_days', true);
    await plan.toggle('wird', true);
    await planner.syncAll(now: DateTime(2026, 12, 10, 12));

    expect(gateway.cancelAllCalls, 1);
    expect(gateway.scheduledAt.length, 3);
    expect(gateway.weekly.length, 1);
  });

  test('قفل الأيام البيض بيلغي معرّفات أيامه التلاتة', () async {
    final item = plan.byId('white_days')!;
    await plan.toggle('white_days', true);
    await planner.disable('white_days');

    final base = planner.gatewayIdFor(item);
    // التلات معرّفات بتاعة ١٣ و١٤ و١٥ لازم تكون ملغية.
    expect(gateway.cancelled, containsAll(<int>[base, base + 1, base + 2]));
    // وكمان المدى الكامل (base..base+7) عشان مفيش إشعار بيفضل مجدول.
    expect(gateway.cancelled.length, 8);
    expect(plan.byId('white_days')!.enabled, isFalse);
  });

  // عيب R4-٣: التذكيرات الهجرية كانت بتتجدول مرة واحدة وتختفي للأبد.
  test('إعادة الجدولة عند فتح التطبيق: بعد ما المنبّه يرنّ بيتجدول تاني',
      () async {
    final item = plan.byId('white_days')!;
    await plan.toggle(item.id, true);

    // أول فتح: ١١ ديسمبر ٢٠٢٦ → ٢٢ و٢٣ و٢٤ ديسمبر.
    await resyncHijriRemindersOnStartup(
      plan: plan,
      planner: planner,
      now: DateTime(2026, 12, 11, 8),
    );
    expect(gateway.scheduledAt.map((e) => e.at.day).toList(),
        <int>[22, 23, 24]);

    // عدّى شهر: فتح تاني يوم ٢٥ ديسمبر بعد ما التلات منبّهات رنّوا.
    gateway.scheduledAt.clear();
    await resyncHijriRemindersOnStartup(
      plan: plan,
      planner: planner,
      now: DateTime(2026, 12, 25, 8),
    );
    expect(gateway.scheduledAt.length, 3, reason: 'لازم يتجدول تاني');
    final days = gateway.scheduledAt
        .map((entry) => HijriDate.fromGregorian(entry.at).day)
        .toList();
    expect(days, <int>[13, 14, 15]);
    expect(gateway.scheduledAt.first.at.month, 1,
        reason: 'الأيام البيض الجاية في يناير ٢٠٢٧');
    // ومفيش مسح لكل الإشعارات (الأذان وغيره).
    expect(gateway.cancelAllCalls, 0);
  });

  test('إعادة الجدولة بتتجاهل التذكيرات المقفولة ومش بتلمس غير الهجري', () async {
    await resyncHijriRemindersOnStartup(
      plan: plan,
      planner: planner,
      now: DateTime(2026, 12, 11, 8),
    );
    expect(gateway.scheduledAt, isEmpty);
    expect(gateway.weekly, isEmpty);
    expect(gateway.cancelAllCalls, 0);
  });

  // عيب R4: القفل كان بيلغي معرّف واحد والتذكير الأسبوعي مسجّل بمعرّف لكل يوم.
  test('قفل تذكير أسبوعي بيلغي معرّفات كل أيامه', () async {
    final gateway = _WeekdayIdGateway();
    final plan = ReminderPlan();
    await plan.load();
    final planner = ReminderPlanner(plan: plan, gateway: gateway);

    await planner.enable('friday_kahf');
    final base = planner.gatewayIdFor(plan.byId('friday_kahf')!);
    expect(gateway.weekly, contains(base + DateTime.friday),
        reason: 'التسجيل بيحصل بمعرّف اليوم');

    await planner.disable('friday_kahf');
    for (final id in gateway.weekly) {
      expect(gateway.cancelled, contains(id),
          reason: 'كل معرّف اتسجل لازم يتلغي عند القفل ($id)');
    }
  });

  test('قفل تذكير مخصص بأيام متعددة بيلغي معرّفات كل الأيام', () async {
    final gateway = _WeekdayIdGateway();
    final plan = ReminderPlan();
    await plan.load();
    final planner = ReminderPlanner(plan: plan, gateway: gateway);

    await plan.addCustom(
      title: 'ورد',
      body: 'اقرأ وردك',
      hour: 7,
      minute: 30,
      weekdays: <int>{DateTime.monday, DateTime.friday},
    );
    final custom = plan.customItems.last;
    // التذكير الجديد بيتفعّل تلقائيًا، فبنجدوله بـsyncAll.
    await planner.syncAll();
    expect(gateway.weekly.length, 2);

    await planner.disable(custom.id);
    for (final id in gateway.weekly) {
      expect(gateway.cancelled, contains(id));
    }
  });

  // عيب R4: التذكيرات كانت بتتعرض كأن تاريخها مؤكد، ورمضان ١٤٤٨ تقديري.
  test('تذكير شهر مش معلن بيقول إن التاريخ تقديري', () async {
    final gateway = _RecordingGateway();
    final plan = ReminderPlan();
    await plan.load();
    final planner = ReminderPlanner(plan: plan, gateway: gateway);

    final item = plan.byId('ramadan')!;
    await planner.scheduleHijri(item, now: DateTime(2026, 12, 11, 12));

    expect(gateway.scheduledAt.length, 1);
    final entry = gateway.scheduledAt.single;
    expect(HijriDate.fromGregorian(entry.at).month, 9);
    expect(entry.at.year, 2027);
    expect(gateway.bodies.single, contains(HijriDate.estimatedNote),
        reason: 'رمضان ١٤٤٨ لسه ما اتعلنش، فلازم تنبيه إن التاريخ تقديري');
  });

  test('تذكير شهر معلن مفيش عليه تنبيه تقديري', () async {
    final gateway = _RecordingGateway();
    final plan = ReminderPlan();
    await plan.load();
    final planner = ReminderPlanner(plan: plan, gateway: gateway);

    // الأيام البيض في شعبان/رمضان ١٤٤٧ المعلنة (فبراير ٢٠٢٦).
    final item = plan.byId('white_days')!;
    await planner.scheduleHijri(item, now: DateTime(2026, 2, 19, 12));

    expect(gateway.scheduledAt, isNotEmpty);
    for (final body in gateway.bodies) {
      expect(body, isNot(contains(HijriDate.estimatedNote)));
    }
  });
}

/// بوابة بتحاكي أندرويد: التذكير الأسبوعي بيتسجل بمعرّف لكل يوم.
class _WeekdayIdGateway extends _RecordingGateway {
  @override
  Future<void> scheduleWeekly({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
    Set<int> weekdays = const <int>{},
  }) async {
    weekly.addAll(weekdays.map((weekday) => id + weekday));
  }}

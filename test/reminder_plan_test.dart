// خطة التذكيرات (ت٦): الافتراضات، الترقية بلا مسح، التذكيرات المخصصة، الأيام.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:quran_fi/services/reminder_schedule.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeGateway implements NotificationGateway {
  bool permission = true;
  int cancelAllCalls = 0;
  final List<int> cancelled = <int>[];
  final List<Map<String, Object>> scheduled = <Map<String, Object>>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => permission;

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
    scheduled.add(<String, Object>{
      'id': id,
      'hour': hour,
      'minute': minute,
      'title': title,
      'weekdays': weekdays.toList()..sort(),
    });
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {}
  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('الخطة بتبدأ بتمانية تذكيرات جاهزة كلها مقفولة', () async {
    final plan = ReminderPlan();
    await plan.load();
    // ١.٠.٨: اتضافت تلات مناسبات هجرية (الأيام البيض، رمضان، عاشوراء).
    expect(plan.items.length, 8);
    expect(plan.enabledItems, isEmpty);
    expect(plan.items.map((item) => item.id), <String>[
      'wird',
      'morning',
      'evening',
      'khatma',
      'friday_kahf',
      'white_days',
      'ramadan',
      'ashura',
    ]);
  });

  test('الكهف يوم الجمعة بس، والورد ٨ مساءً', () async {
    final plan = ReminderPlan();
    await plan.load();
    final kahf = plan.byId('friday_kahf')!;
    expect(kahf.weekdays, <int>{5});
    expect(kahf.repeatsOn(5), isTrue);
    expect(kahf.repeatsOn(1), isFalse);
    final wird = plan.byId('wird')!;
    expect(<int>[wird.hour, wird.minute], <int>[20, 0]);
  });

  test('التفعيل والحفظ بيرجعوا بعد إعادة التحميل', () async {
    final first = ReminderPlan();
    await first.load();
    await first.toggle('morning', true);
    await first.setTime('morning', hour: 5, minute: 45);

    final second = ReminderPlan();
    await second.load();
    final morning = second.byId('morning')!;
    expect(morning.enabled, isTrue);
    expect(<int>[morning.hour, morning.minute], <int>[5, 45]);
  });

  test('التذكيرات الجاهزة الجديدة بتتضاف بلا ما تمسح المحفوظ', () async {
    final first = ReminderPlan();
    await first.load();
    await first.toggle('wird', true);
    // محاكاة نسخة قديمة محفوظة فيها تذكير واحد بس.
    SharedPreferences.setMockInitialValues(<String, Object>{
      ReminderPlan.prefsKey: <String>[
        '{"id":"wird","kind":"wird","title":"ورد القرآن","body":"","hour":20,"minute":0,"enabled":true,"weekdays":[]}'
      ],
    });
    final upgraded = ReminderPlan();
    await upgraded.load();
    expect(upgraded.items.length, 8);
    expect(upgraded.byId('wird')!.enabled, isTrue);
  });

  test('تذكير المستخدم بيتضاف ويتحذف، والجاهز ما بيتحذفش', () async {
    final plan = ReminderPlan();
    await plan.load();
    final added = await plan.addCustom(
      title: '  مراجعة حفظ  ',
      body: 'صفحة جديدة',
      hour: 17,
      minute: 15,
      weekdays: <int>{6},
    );
    expect(added, isTrue);
    expect(plan.customItems.length, 1);
    final custom = plan.customItems.single;
    expect(custom.title, 'مراجعة حفظ');
    expect(custom.enabled, isTrue);
    expect(custom.repeatsOn(6), isTrue);

    await plan.remove('wird');
    expect(plan.byId('wird'), isNotNull, reason: 'الجاهز بيتقفل مش بيتحذف');

    await plan.remove(custom.id);
    expect(plan.customItems, isEmpty);
  });

  test('العنوان الفاضي ما بيتضافش', () async {
    final plan = ReminderPlan();
    await plan.load();
    expect(await plan.addCustom(title: '   ', hour: 9, minute: 0), isFalse);
    expect(plan.customItems, isEmpty);
  });

  test('المجدول بيجدول المفعّل بس، وبمعرّفات ثابتة، ويلغي الكل أولًا', () async {
    final gateway = _FakeGateway();
    final plan = ReminderPlan();
    await plan.load();
    final planner = ReminderPlanner(plan: plan, gateway: gateway);

    await planner.enable('wird');
    expect(gateway.cancelAllCalls, 1);
    expect(gateway.scheduled.length, 1);
    expect(gateway.scheduled.single['hour'], 20);

    await planner.enable('friday_kahf');
    expect(gateway.scheduled.length, 3);
    final kahf = gateway.scheduled.last;
    expect(kahf['weekdays'], <int>[5]);
    expect(kahf['id'], ReminderPlanner.idBase + 4 * 10);

    await planner.disable('wird');
    expect(gateway.cancelled, contains(ReminderPlanner.idBase));
    expect(plan.enabledItems.length, 1);
  });

  test('رفض الإذن ما بيفعّلش التذكير', () async {
    final gateway = _FakeGateway()..permission = false;
    final plan = ReminderPlan();
    await plan.load();
    final planner = ReminderPlanner(plan: plan, gateway: gateway);
    expect(await planner.enable('evening'), ReminderEnableResult.permissionDenied);
    expect(plan.byId('evening')!.enabled, isFalse);
  });

  test('أثناء الإنصات مفيش جدولة', () async {
    final gateway = _FakeGateway();
    final plan = ReminderPlan();
    await plan.load();
    await plan.toggle('wird', true);
    final planner = ReminderPlanner(plan: plan, gateway: gateway);
    await planner.syncAll(isListening: true);
    expect(gateway.cancelAllCalls, 1);
    expect(gateway.scheduled, isEmpty);
  });

  test('تذكير الورد القديم المفعّل بيترحّل مرة واحدة بنفس الوقت', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reminderHour': 21,
      'reminderMinute': 30,
      'reminderEnabled': true,
    });
    final plan = ReminderPlan();
    await plan.load();
    final wird = plan.byId('wird')!;
    expect(wird.enabled, isTrue);
    expect(<int>[wird.hour, wird.minute], <int>[21, 30]);
    // النظام القديم اتقفل حتى ما يجدولش إشعارًا ثانيًا.
    expect(await SharedPrefs.getReminder(), isNotNull);
    expect((await SharedPrefs.getReminder())!.enabled, isFalse);
  });

  test('الترحيل ما بيكررش لو المستخدم فتح الإعدادات كذا مرة', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reminderHour': 21,
      'reminderMinute': 30,
      'reminderEnabled': true,
    });
    final first = ReminderPlan();
    await first.load();
    await first.setTime('wird', hour: 19, minute: 0);

    final second = ReminderPlan();
    await second.load();
    final third = ReminderPlan();
    await third.load();

    expect(third.items.where((item) => item.id == 'wird').length, 1);
    expect(third.byId('wird')!.hour, 19, reason: 'وقت المستخدم ما يتلغيش');
    expect(third.enabledItems.where((item) => item.id == 'wird').length, 1);
  });

  test('تذكيران مفعّلان بنفس الوقت ونفس الهدف مرفوضان', () async {
    final plan = ReminderPlan();
    await plan.load();
    expect(await plan.toggle('wird', true), isTrue);
    // تذكير المستخدم بنفس عنوان الورد ونفس الوقت.
    await plan.addCustom(title: 'ورد القرآن', hour: 20, minute: 0);
    final duplicate = plan.customItems.single;
    expect(await plan.toggle(duplicate.id, true), isFalse);
    expect(duplicate.enabled, isFalse, reason: 'التفعيل التاني يُرفض');
  });

  test('تغيير الوقت لوقت مستخدم بهدف مفعّل مرفوض', () async {
    final plan = ReminderPlan();
    await plan.load();
    await plan.toggle('wird', true); // ٢٠:٠٠
    await plan.addCustom(title: 'ورد القرآن', hour: 9, minute: 0);
    final duplicate = plan.customItems.single;
    expect(
      await plan.setTime(duplicate.id, hour: 20, minute: 0),
      isFalse,
      reason: 'الوقت ده فيه تذكير مفعّل بنفس الهدف',
    );
    expect(<int>[duplicate.hour, duplicate.minute], <int>[9, 0]);
  });

  test('مفيش تذكيرين مفعّلين بنفس الوقت ونفس الهدف بعد الترحيل', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reminderHour': 20,
      'reminderMinute': 0,
      'reminderEnabled': true,
    });
    final plan = ReminderPlan();
    await plan.load();
    final seen = <String>{};
    for (final item in plan.enabledItems) {
      final key = '${item.hour}:${item.minute}:${item.title.trim()}';
      expect(seen.add(key), isTrue, reason: 'تذكير مكرر: $key');
    }
  });

  test('أول موعد بيحترم أيام التكرار', () {
    final monday = DateTime(2026, 12, 14, 8); // الاثنين
    final friday = ReminderSchedule.nextOccurrenceOn(
      hour: 9,
      minute: 0,
      now: monday,
      weekdays: <int>{5},
    );
    expect(friday.weekday, 5);
    expect(friday.day, 18);
    final today = ReminderSchedule.nextOccurrenceOn(
      hour: 23,
      minute: 30,
      now: monday,
      weekdays: const <int>{},
    );
    expect(today.day, 14);
  });
}

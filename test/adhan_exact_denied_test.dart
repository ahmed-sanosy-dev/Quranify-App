// إذن المنبّهات الدقيقة مرفوض: الأذان بيفضل شغال بمؤقت غير دقيق.
//
// قرار ٢٠ ديسمبر ٢٠٢٦ (تعديل لسياسة ١٥ ديسمبر): الأذان ما يقفش خالص لما
// الإذن يترفض. بينزل منبّه غير دقيق (ممكن يتأخر دقايق) والواجهة بتقول ده في
// سطر واحد. سبب التغيير: أذان متأخر أنفع من مفيش أذان، والبديل القديم كان
// بيخلّي التطبيق يبان معطّل بسبب صلاحية. الاختبار ده بيثبّت السلوك الجديد.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_alarms.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements NotificationGateway {
  final List<int> scheduled = <int>[];
  final List<int> cancelled = <int>[];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<bool> requestExactAlarmsPermission() async => true;

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async =>
      scheduled.add(id);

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
  }) async {}

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async {}
}

class _Alarms extends AdhanAlarms {
  _Alarms({required this.exact});

  final bool exact;
  final List<int> scheduled = <int>[];

  @override
  Future<bool> canScheduleExact() async => exact;

  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String rawResource,
    required String prayer,
    String? recording,
  }) async {
    scheduled.add(id);
    return exact;
  }

  /// الجدولة غير الدقيقة — المسار الجديد لما الإذن مرفوض.
  final List<int> inexact = <int>[];

  @override
  Future<bool> scheduleInexact({
    required int id,
    required DateTime at,
    required String rawResource,
    required String prayer,
    String? recording,
  }) async {
    inexact.add(id);
    return true;
  }

  final List<int> cancelled = <int>[];
  int cancelAllCalls = 0;

  @override
  Future<void> cancelAll() async => cancelAllCalls++;

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

Future<PrayerSettings> _adhanSettings() async {
  final settings = PrayerSettings();
  await settings.load();
  await settings.setSound(PrayerSound.makkah);
  await settings.setEnabled(PrayerName.fajr, true);
  return settings;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('إذن مرفوض ⇒ منبّه غير دقيق، والأذان شغال', () async {
    final settings = await _adhanSettings();
    final gateway = _Gateway();
    final alarms = _Alarms(exact: false);
    final scheduler =
        AdhanScheduler(settings: settings, gateway: gateway, alarms: alarms);

    final count = await scheduler.sync(now: DateTime(2026, 12, 15, 1));
    expect(alarms.cancelAllCalls, 1,
        reason: 'مسح كامل لكل معرّفات الأذان قبل إعادة الجدولة');

    expect(count, greaterThan(0), reason: 'الأذان شغال، مش متوقف');
    expect(alarms.inexact, isNotEmpty,
        reason: 'البديل غير الدقيق هو المسار المسموح لما الإذن مرفوض');
    expect(alarms.scheduled, isEmpty,
        reason: 'مفيش منبّه دقيق من غير إذن');
    expect(gateway.scheduled, isEmpty,
        reason: 'مفيش إشعار بديل — الصوت من المنبّه نفسه');
    expect(scheduler.inexactScheduled, greaterThan(0));
    expect(scheduler.blockedByExact, 0,
        reason: 'مفيش حجب: كل صلاة مفعّلة اتجدولت غير دقيقة');
  });

  test('إذن ممنوح ⇒ منبّه أصلي بيتجدول', () async {
    final settings = await _adhanSettings();
    final gateway = _Gateway();
    final alarms = _Alarms(exact: true);
    final scheduler =
        AdhanScheduler(settings: settings, gateway: gateway, alarms: alarms);

    final count = await scheduler.sync(now: DateTime(2026, 12, 15, 1));

    expect(count, greaterThan(0));
    expect(alarms.scheduled, isNotEmpty);
    expect(gateway.scheduled, isEmpty);
    expect(scheduler.blockedByExact, 0);
  });

  test('من غير AdhanAlarms ⇒ عيب توصيل، مش إشعار بصوت', () async {
    final settings = await _adhanSettings();
    final gateway = _Gateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    final count = await scheduler.sync(now: DateTime(2026, 12, 15, 1));
    expect(count, 0);
    expect(gateway.scheduled, isEmpty,
        reason: 'مفيش إشعار بديل: الصوت لازم يطلع من المنبّه نفسه');
    expect(scheduler.blockedByExact, greaterThan(0),
        reason: 'من غير قناة منبّهات مفيش جدولة أصلًا — والعداد بيقول ده');
  });
}

// عيوب R3 في المواقيت والأذان: نافذة الجدولة وإعادة الجدولة عند الفتح،
// وطلب إذن الإشعارات وقت التفعيل، وعدد المدن.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reminder_boot.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_adhan_alarms.dart';

class _RecordingGateway implements NotificationGateway {
  final List<int> scheduledIds = <int>[];
  final List<int> cancelledIds = <int>[];
  int permissionRequests = 0;
  bool grant = true;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return grant;
  }

  @override
  Future<void> scheduleAt({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    String? soundResource,
  }) async {
    scheduledIds.add(id);
  }

  @override
  Future<void> cancel(int id) async => cancelledIds.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('R3-٢: الأذان بيتجدول ٧ أيام مش ٣', () async {
    final settings = PrayerSettings();
    await settings.load();
    for (final name in PrayerName.values) {
      await settings.setEnabled(name, true);
    }
    final gateway = _RecordingGateway();
    final scheduler = AdhanScheduler(
        settings: settings, gateway: gateway, alarms: FakeAdhanAlarms());

    // ١٠ ديسمبر الساعة ٤ صباحًا: ٥ صلوات × ٧ أيام (ما عدا اللي فاتت النهاردة).
    final count = await scheduler.sync(now: DateTime(2026, 12, 10, 4));

    expect(AdhanScheduler.daysAhead, 7);
    expect(count, greaterThanOrEqualTo(30));
    expect(count, lessThanOrEqualTo(35));
  });

  test('R3-٢: إعادة الجدولة عند الفتح بتشتغل من غير ما ترمي', () async {
    final settings = PrayerSettings();
    await settings.load();
    final gateway = _RecordingGateway();
    final scheduler = AdhanScheduler(settings: settings, gateway: gateway);

    await resyncAdhanOnStartup(
      scheduler: scheduler,
      now: DateTime(2026, 12, 10, 4),
    );

    // مفيش صلوات مفعّلة افتراضيًا، فالمطلوب إن كل المعرّفات تتلغي بلا استثناء.
    expect(gateway.cancelledIds, isNotEmpty);
  });

  test('R3-٤: نص العدّاد التنازلي بالعربي', () {
    expect(countdownLabel(const Duration(minutes: 12)), '١٢ دقيقة');
    expect(countdownLabel(const Duration(hours: 2, minutes: 5)),
        '٢ ساعة و٥ دقيقة');
    expect(countdownLabel(const Duration(hours: 1)), '١ ساعة');
    expect(countdownLabel(const Duration(seconds: 20)), 'أقل من دقيقة');
  });

  test('R3-١: أقرب مدينة من إحداثيات الموقع', () {
    // رشيد نفسها.
    expect(nearestCity(31.4044, 30.4164).nameAr, 'رشيد');
    // الإسكندرية (٣١.٢٠، ٢٩.٩٢) أقرب لرشيد من القاهرة.
    expect(nearestCity(31.20, 29.92).nameAr, 'الإسكندرية');
    // أسوان.
    expect(nearestCity(24.09, 32.90).nameAr, 'أسوان');
    // نقطة في البحر المتوسط قريبة من الساحل: لازم ترجّع مدينة مش ترمي.
    expect(nearestCity(31.6, 30.5).nameAr, isNotEmpty);
  });

  test('R3-٥: قايمة المدن اتوسّعت', () {
    expect(PrayerCity.presets.length, greaterThanOrEqualTo(20));
    expect(
      PrayerCity.presets.map((city) => city.nameAr),
      containsAll(<String>['رشيد', 'القاهرة', 'الإسكندرية', 'أسوان', 'المنيا']),
    );
  });
}

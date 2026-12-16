// المواقيت لازم تتبع توقيت الجهاز الفعلي حتى لو قراءة اسم المنطقة فشلت.
//
// العيب اللي بيمنعه الاختبار: `configureTimeZone` كانت بتسكت على الخطأ،
// و`tz.local` بيفضل UTC افتراضيًا ⇒ مستخدم في القاهرة هاتفه على منطقة فشلت
// قراءتها كان هيشوف المواقيت مزحزحة ساعتين وبلا أي رسالة.
//
// الاختبار بيتشغّل تحت أكتر من `TZ` (UTC وAsia/Riyadh وAfrica/Cairo):
// بيقيس إن المواقيت بتتحرك مع الجهاز، مش إنها ثابتة على UTC.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(tzdata.initializeTimeZones);

  test('اسم منطقة الجهاز لما يفشل: tz.local بياخد فرق الجهاز مش UTC',
      () async {
    // في التيست بلجن flutter_timezone مش موجود، فـ`getLocalTimezone` بترمي
    // ومسار الفشل هو اللي بيتنفّذ — وده بالظبط اللي بنقيسه.
    await PrayerCalculator.configureTimeZone();

    final device = DateTime.now().timeZoneOffset;
    expect(tz.local.currentTimeZone.offset, device,
        reason: 'tz.local على ${tz.local.currentTimeZone.offset} '
            'والجهاز على $device');
  });

  test('المواقيت بتتحرك مع الجهاز: الفجر بياخد نفس فرق الجهاز', () async {
    await PrayerCalculator.configureTimeZone();
    final device = DateTime.now().timeZoneOffset;

    final times = PrayerCalculator.timesFor(
      city: const PrayerCity('رشيد', 31.4044, 30.4164),
      date: DateTime(2026, 12, 10),
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.standard,
    );

    expect(times, isNotEmpty);
    for (final entry in times.entries) {
      expect(entry.value.timeZoneOffset, device,
          reason: '${entry.key} على ${entry.value.timeZoneOffset} '
              'والجهاز على $device');
    }
  });
}

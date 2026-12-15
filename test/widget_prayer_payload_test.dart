// بيانات ودجت المواقيت: الصلاة الجاية والعدّاد لازم يكونوا صادقين.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/widget_prayer_payload.dart';

Map<PrayerName, DateTime> _times(DateTime day) => <PrayerName, DateTime>{
      PrayerName.fajr: DateTime(day.year, day.month, day.day, 5, 3),
      PrayerName.dhuhr: DateTime(day.year, day.month, day.day, 11, 50),
      PrayerName.asr: DateTime(day.year, day.month, day.day, 14, 47),
      PrayerName.maghrib: DateTime(day.year, day.month, day.day, 17, 17),
      PrayerName.isha: DateTime(day.year, day.month, day.day, 18, 40),
    };

void main() {
  final day = DateTime(2026, 12, 15);

  test('الصلاة الجاية هي اللي وقتها لسه جاي', () {
    final times = _times(day);
    final next = WidgetPrayerData.nextAfter(times, DateTime(2026, 12, 15, 12));
    expect(next.name, PrayerName.asr);
    expect(next.at, times[PrayerName.asr]);
  });

  test('بعد العشاء الصلاة الجاية فجر بكرة', () {
    final times = _times(day);
    final next =
        WidgetPrayerData.nextAfter(times, DateTime(2026, 12, 15, 23, 30));
    expect(next.name, PrayerName.fajr);
    expect(next.at.day, 16);
    expect(next.at.hour, 5);
    expect(next.at.minute, 3);
  });

  test('الحمولة فيها الستة مواقيت والاسم بالعربي ومفتاح اليوم', () {
    final data = WidgetPrayerData.from(
      times: _times(day),
      now: DateTime(2026, 12, 15, 12),
      hijri: HijriDate.fromGregorian(day),
    );
    final map = data.toMap();
    expect(map['day'], '2026-12-15');
    expect(map['next_name'], 'العصر');
    expect((map['next_at'] as int),
        _times(day)[PrayerName.asr]!.millisecondsSinceEpoch);
    for (final name in PrayerName.values) {
      expect(map['time_${name.name}'], isNotNull, reason: name.name);
    }
  });

  test('الوقت بأرقام عربية-هندية', () {
    expect(WidgetPrayerData.clock(DateTime(2026, 12, 15, 5, 3)), '٥:٠٣');
    expect(WidgetPrayerData.clock(DateTime(2026, 12, 15, 17, 17)), '١٧:١٧');
  });
}

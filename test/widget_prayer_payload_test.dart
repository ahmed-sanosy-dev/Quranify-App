// بيانات ودجت المواقيت: الصلاة الجاية والعدّاد لازم يكونوا صادقين.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/widget_prayer_payload.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

Map<PrayerName, DateTime> _times(DateTime day) => <PrayerName, DateTime>{
      PrayerName.fajr: DateTime(day.year, day.month, day.day, 5, 3),
      PrayerName.dhuhr: DateTime(day.year, day.month, day.day, 11, 50),
      PrayerName.asr: DateTime(day.year, day.month, day.day, 14, 47),
      PrayerName.maghrib: DateTime(day.year, day.month, day.day, 17, 17),
      PrayerName.isha: DateTime(day.year, day.month, day.day, 18, 40),
    };

void main() {
  // الودجت بيصيغ بتوقيت القاهرة، فالاختبار بيشتغل في نفس التوقيت عشان
  // التوقعات تكون على اللحظات نفسها (اختبار التوقيت بيعمل العكس بنفسه).
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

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
    // ١٥ ديسمبر ٢٠٢٦: النص الجاهز ١٢ ساعة بـص/م بيتبعت مع الحمولة، فالودجت
    // بيرسمه زي ما هو ومفيش صيغتين بيتخالفوا (كان ١٣:٣٨ جنب ١:٠٤).
    expect(map['next_label'], '٢:٤٧ م');
    expect(map['time_fajr_label'], '٥:٠٣ ص');
    expect(map['time_asr_label'], '٢:٤٧ م');
    expect(map['time_isha_label'], '٦:٤٠ م');
    for (final name in PrayerName.values) {
      final label = map['time_${name.name}_label'] as String;
      expect(label, anyOf(endsWith(' ص'), endsWith(' م')),
          reason: '${name.name}: الوقت لازم ينتهي بـص أو م');
      expect(RegExp(r'[0-9]').hasMatch(label), isFalse,
          reason: '${name.name}: مفيش أرقام لاتينية');
    }
  });

  test('الحمولة فيها بكرة كمان عشان الودجت يقلب لوحده عند نص الليل', () {
    final tomorrowTimes = _times(day.add(const Duration(days: 1)));
    final data = WidgetPrayerData.from(
      times: _times(day),
      now: DateTime(2026, 12, 15, 12),
      hijri: HijriDate.fromGregorian(day),
      sunrise: DateTime(2026, 12, 15, 6, 27),
      tomorrow: WidgetPrayerData.from(
        times: tomorrowTimes,
        now: day.add(const Duration(days: 1)),
        hijri: HijriDate.fromGregorian(day.add(const Duration(days: 1))),
        sunrise: DateTime(2026, 12, 16, 6, 28),
      ),
    );
    final map = data.toMap();
    expect(map['tomorrow_day'], '2026-12-16');
    expect(map['tomorrow_time_sunrise'], isNotNull);
    expect(map['tomorrow_time_fajr_label'], '٥:٠٣ ص');
    expect(map['tomorrow_next_label'], isNotNull);
    // النهارده زي ما هو جنب بكرة.
    expect(map['day'], '2026-12-15');
  });

  test('الودجت بيعرض بتوقيت القاهرة زي الشاشة، مش بتوقيت الجهاز', () {
    // ١٦ ديسمبر ٢٠٢٦: الجهاز على UTC والقاهرة +٣، فالودجت عرض ١:٠٤ ص والشاشة
    // ٤:٠٤ ص لنفس اللحظة.
    // جهاز في UTC: الشاشة بتعرض بتوقيت القاهرة، والودجت لازم يقول نفس الحاجة.
    tz.setLocalLocation(tz.getLocation('UTC'));
    addTearDown(() => tz.setLocalLocation(tz.getLocation('Africa/Cairo')));
    final fajr = DateTime.utc(2026, 12, 15, 1, 4);
    expect(
      WidgetPrayerData.widgetLabel(fajr),
      PrayerCalculator.labelIn(fajr, zone: PrayerCalculator.egyptZone),
    );
    expect(WidgetPrayerData.widgetLabel(fajr),
        isNot(PrayerCalculator.label(fajr)));
    // ديسمبر: القاهرة +٢، فـ٠١:٠٤ UTC = ٠٣:٠٤ ص بالقاهرة.
    expect(WidgetPrayerData.widgetLabel(fajr), '٣:٠٤ ص');
  });

  test('الوقت بأرقام عربية-هندية', () {
    // ١٢ ساعة بـص/م، أرقام عربية-هندية، مفيش ٢٤ ساعة في الودجت.
    expect(WidgetPrayerData.clock(DateTime(2026, 12, 15, 5, 3)), '٥:٠٣ ص');
    expect(WidgetPrayerData.clock(DateTime(2026, 12, 15, 17, 17)), '٥:١٧ م');
    expect(WidgetPrayerData.clock(DateTime(2026, 12, 15, 0, 4)), '١٢:٠٤ ص');
    expect(WidgetPrayerData.clock(DateTime(2026, 12, 15, 12, 0)), '١٢:٠٠ م');
  });
}

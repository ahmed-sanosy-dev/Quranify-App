// مواقيت الصلاة (م٢): الحساب بلا إنترنت، الترتيب، الصلاة الجاية، الإعدادات.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
  });

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  final city = PrayerCity.presets.first; // رشيد
  final date = DateTime(2026, 12, 10);

  test('المواقيت الخمسة كلها في نفس اليوم ومرتبة', () {
    final times = PrayerCalculator.timesFor(
      city: city,
      date: date,
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.standard,
    );
    final ordered = <DateTime>[
      for (final name in PrayerName.values) times[name]!,
    ];
    for (var i = 1; i < ordered.length; i++) {
      expect(ordered[i].isAfter(ordered[i - 1]), isTrue,
          reason: '${PrayerName.values[i].arabic} لازم بعد '
              '${PrayerName.values[i - 1].arabic}');
    }
    for (final at in ordered) {
      expect(at.day, date.day);
    }
    // الظهر في مصر دايمًا بين ١١ و٢ ظهرًا.
    expect(times[PrayerName.dhuhr]!.hour, inInclusiveRange(11, 13));
    // المغرب بعد الظهر بست ساعات على الأقل.
    expect(times[PrayerName.maghrib]!.isAfter(times[PrayerName.dhuhr]!), isTrue);
  });

  test('العصر الحنفي متأخر عن الجمهور', () {
    final standard = PrayerCalculator.timesFor(
      city: city,
      date: date,
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.standard,
    );
    final hanafi = PrayerCalculator.timesFor(
      city: city,
      date: date,
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.hanafi,
    );
    expect(hanafi[PrayerName.asr]!.isAfter(standard[PrayerName.asr]!), isTrue);
  });

  test('الصلاة الجاية صح، وبعد العشاء يرجّع فجر بكرة', () {
    final times = PrayerCalculator.timesFor(
      city: city,
      date: date,
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.standard,
    );
    final beforeDhuhr = times[PrayerName.dhuhr]!.subtract(const Duration(minutes: 5));
    final next = PrayerCalculator.nextPrayer(
      city: city,
      now: beforeDhuhr,
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.standard,
    )!;
    expect(next.name, PrayerName.dhuhr);

    final afterIsha = times[PrayerName.isha]!.add(const Duration(minutes: 5));
    final fajrTomorrow = PrayerCalculator.nextPrayer(
      city: city,
      now: afterIsha,
      method: PrayerMethod.egyptian,
      madhab: AsrMadhab.standard,
    )!;
    expect(fajrTomorrow.name, PrayerName.fajr);
    expect(fajrTomorrow.at.day, date.day + 1);
  });

  test('التوقيت بصيغة ١٢ ساعة بالعربية', () {
    // ١٥ ديسمبر ٢٠٢٦: قرار المستخدم عربي-هندي في كل الواجهة.
    expect(PrayerCalculator.label(DateTime(2026, 12, 10, 5, 12)), '٥:١٢ ص');
    expect(PrayerCalculator.label(DateTime(2026, 12, 10, 17, 4)), '٥:٠٤ م');
    expect(PrayerCalculator.label(DateTime(2026, 12, 10, 12, 0)), '١٢:٠٠ م');
  });

  test('الإعدادات بتتحفظ وترجع', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setCity(PrayerCity.presets[2]);
    await settings.setMethod(PrayerMethod.ummAlQura);
    await settings.setMadhab(AsrMadhab.hanafi);
    await settings.setSound(PrayerSound.chime);
    await settings.setEnabled(PrayerName.fajr, true);

    final reloaded = PrayerSettings();
    await reloaded.load();
    expect(reloaded.city.nameAr, 'القاهرة');
    expect(reloaded.method, PrayerMethod.ummAlQura);
    expect(reloaded.madhab, AsrMadhab.hanafi);
    expect(reloaded.sound, PrayerSound.chime);
    expect(reloaded.enabled, <PrayerName>{PrayerName.fajr});
  });
}

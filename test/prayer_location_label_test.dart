// صف الموقع بيقول **مين اختار المدينة**: الجهاز، ولا التطبيق (افتراضي)،
// ولا المستخدم (يدوي). الافتراضي كان بيتكتب «يدوي»، فمستخدم رفض إذن الموقع
// كان بيقرا «رشيد · يدوي» ويحسب إنه هو اللي اختارها.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('أول تشغيل: المدينة افتراضية مش «مختارة»', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = PrayerSettings();
    await settings.load();
    expect(settings.city.nameAr, 'رشيد');
    expect(settings.cityWasChosen, isFalse,
        reason: 'المستخدم ما اختارهاش — الشاشة لازم تقول «افتراضي»');
  });

  test('بعد الاختيار: «يدوي»', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = PrayerSettings();
    await settings.load();
    await settings.setCity(PrayerCity.presets[2]);
    expect(settings.city.nameAr, 'القاهرة');
    expect(settings.cityWasChosen, isTrue);
  });

  test('الاختيار بيفضل محفوظ بعد إعادة الفتح', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final first = PrayerSettings();
    await first.load();
    await first.setCity(PrayerCity.presets[1]);
    final second = PrayerSettings();
    await second.load();
    expect(second.city.nameAr, 'الإسكندرية');
    expect(second.cityWasChosen, isTrue);
  });
}

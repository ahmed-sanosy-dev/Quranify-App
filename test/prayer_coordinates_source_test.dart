// مصدر إحداثيات المواقيت: دقيق / تقريبي / يدوي.
//
// عيب (أحمد، ١٢ ديسمبر ٢٠٢٦): الشاشة كانت بتقول «موقعك اتحدد · أقرب مدينة:
// طنطا» والاسم بياخد مكان الإحداثيات. المطلوب تلات حالات، وكل واحدة بتعرض
// المدخل اللي اتحسب بيه فعلًا: الاسم المعروض، الإحداثيات المعروضة، والنص
// اللي بيقول مصدر البيانات.
//
// كل الإحداثيات هنا صناعية، مش موقع أحمد.
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('دقيق: الاسم والإحداثيات والمصدر بيطابقوا مدخل الجهاز', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(
      31.123456,
      30.654321,
      fromDevice: true,
      accuracyMeters: 12,
    );

    final coordinates = settings.coordinates;
    expect(coordinates.source, PrayerCoordinateSource.preciseFix);
    expect(coordinates.sourceLabel, 'موقع الجهاز · دقيق');
    expect(coordinates.coordinatesLabel, '31.123456، 30.654321');
    expect(coordinates.accuracyLabel, 'دقيق ± ١٢ متر');
    expect(coordinates.placeRowLabel, 'أقرب اسم مدينة في قايمة التطبيق');
    expect(coordinates.placeLabel,
        startsWith(nearestCity(31.123456, 30.654321).nameAr));

    // المعروض هو المستخدم في الحساب بالحرف.
    expect(settings.calculationLatitude, coordinates.latitude);
    expect(settings.calculationLongitude, coordinates.longitude);
    expect(settings.calculationLatitude, 31.123456);
  });

  test('تقريبي: الإحداثيات بأقل خانات والنص بيقول تقريبي', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(
      31.1234,
      30.6543,
      fromDevice: true,
      accuracyMeters: 1800,
    );

    final coordinates = settings.coordinates;
    expect(coordinates.source, PrayerCoordinateSource.approximateFix);
    expect(coordinates.sourceLabel, 'موقع الجهاز · تقريبي');
    // ثلاث خانات ≈ ١١٠ متر، جوّه هامش خطأ الإذن التقريبي.
    expect(coordinates.coordinatesLabel, '31.123، 30.654');
    expect(coordinates.accuracyLabel, 'تقريبي ± ٢ كم');
    expect(coordinates.placeLabel,
        startsWith(nearestCity(31.1234, 30.6543).nameAr));
    expect(settings.calculationLatitude, coordinates.latitude);
    expect(settings.calculationLongitude, coordinates.longitude);
  });

  test('دقة مش معلومة: مش بنقول دقيق', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(31.1234, 30.6543, fromDevice: true);

    final coordinates = settings.coordinates;
    expect(coordinates.source, PrayerCoordinateSource.approximateFix);
    expect(coordinates.accuracyLabel, 'الدقة مش معلومة');
  });

  test('مرفوض/يدوي: مدينة يدوية وإحداثياتها هي المستخدمة', () async {
    final settings = PrayerSettings();
    await settings.load();

    final coordinates = settings.coordinates;
    expect(coordinates.source, PrayerCoordinateSource.manual);
    expect(coordinates.sourceLabel, 'مدينة يدوية');
    expect(coordinates.placeRowLabel, 'المدينة المختارة');
    expect(coordinates.placeLabel, 'رشيد');
    expect(coordinates.coordinatesLabel, '31.404400، 30.416400');
    expect(settings.calculationLatitude, coordinates.latitude);
    expect(settings.calculationLongitude, coordinates.longitude);
    // مفيش أي ادعاء إن دي إحداثيات جهاز.
    expect(coordinates.fromDevice, isFalse);
  });

  test('إحداثيات مكتوبة بإيد المستخدم مش موقع جهاز', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(24.0889, 32.8998);

    final coordinates = settings.coordinates;
    expect(coordinates.source, PrayerCoordinateSource.manual);
    expect(coordinates.fromDevice, isFalse);
    expect(coordinates.placeLabel, 'أسوان');
    expect(settings.calculationLatitude, coordinates.latitude);
  });

  test('مصدر الإحداثيات بيفضل بعد إعادة التشغيل', () async {
    final settings = PrayerSettings();
    await settings.load();
    await settings.setLocation(
      31.123456,
      30.654321,
      fromDevice: true,
      accuracyMeters: 12,
    );

    final reopened = PrayerSettings();
    await reopened.load();
    expect(reopened.coordinates.source, PrayerCoordinateSource.preciseFix);
    expect(reopened.coordinates.accuracyMeters, 12);
  });
}

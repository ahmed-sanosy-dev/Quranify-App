// حساب القبلة: زاوية الكعبة، الانحراف، والمعايرة.
// القيم المرجعية محسوبة بالدائرة العظمى على إحداثيات الكعبة المعروفة
// (٢١٫٤٢٢٥ شمالًا، ٣٩٫٨٢٥٢ شرقًا).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/qibla.dart';

void main() {
  test('زاوية الكعبة من مدن مصرية معروفة', () {
    final rosetta = Qibla.bearingToKaaba(latitude: 31.4044, longitude: 30.4164);
    final cairo = Qibla.bearingToKaaba(latitude: 30.0444, longitude: 31.2357);
    final alex = Qibla.bearingToKaaba(latitude: 31.2001, longitude: 29.9187);
    final aswan = Qibla.bearingToKaaba(latitude: 24.0889, longitude: 32.8998);

    expect(rosetta, closeTo(137.63, 0.1));
    expect(cairo, closeTo(136.14, 0.1));
    expect(alex, closeTo(135.44, 0.1));
    expect(aswan, closeTo(111.29, 0.1));
    for (final value in <double>[rosetta, cairo, alex, aswan]) {
      expect(value, inInclusiveRange(0, 360));
    }
  });

  test('من مكة نفسها الاتجاه غربًا', () {
    final fromMakkah =
        Qibla.bearingToKaaba(latitude: 21.4225, longitude: 39.8262);
    expect(fromMakkah, closeTo(268.66, 1));
  });

  test('الانحراف يلف حول ٣٦٠ ولا يطلع برة ±١٨٠', () {
    expect(
      Qibla.deviation(qiblaBearing: 137, deviceHeading: 137),
      closeTo(0, 1e-9),
    );
    // الجهاز متجه ١٠° والقبلة ٣٥٠°: الفرق ٣٤٠ يعني -٢٠ (شمال).
    expect(
      Qibla.deviation(qiblaBearing: 350, deviceHeading: 10),
      closeTo(-20, 1e-9),
    );
    // العكس: +٢٠ (يمين).
    expect(
      Qibla.deviation(qiblaBearing: 10, deviceHeading: 350),
      closeTo(20, 1e-9),
    );
    for (var heading = 0; heading < 360; heading += 7) {
      final value =
          Qibla.deviation(qiblaBearing: 137, deviceHeading: heading.toDouble());
      expect(value, inInclusiveRange(-180, 180));
    }
  });

  test('هامش القبلة خمس درجات', () {
    expect(Qibla.isAligned(0), isTrue);
    expect(Qibla.isAligned(5), isTrue);
    expect(Qibla.isAligned(-4.9), isTrue);
    expect(Qibla.isAligned(5.1), isFalse);
    expect(Qibla.isAligned(-30), isFalse);
  });

  test('المعايرة: المجال الأرضي المعقول بين ٢٠ و٦٥ ميكروتسلا', () {
    expect(Qibla.needsCalibration(mx: 20, my: 15, mz: -30), isFalse);
    expect(Qibla.needsCalibration(mx: 5, my: 5, mz: 5), isTrue);
    expect(Qibla.needsCalibration(mx: 80, my: 80, mz: 80), isTrue);
  });

  test('الاتجاه من الحسّاسين: الجهاز أفقي وموجّه شمالًا', () {
    // تسارع الجاذبية على المحور z بس، والمغناطيسية على المحور y (شمال).
    final heading = Qibla.headingFromSensors(
      ax: 0,
      ay: 0,
      az: 9.81,
      mx: 0,
      my: 30,
      mz: -10,
    );
    expect(heading, isNotNull);
    expect(heading!, closeTo(0, 0.5));
  });

  test('الاتجاه من الحسّاسين: الجهاز أفقي وموجّه شرقًا', () {
    // لفة ٩٠° يمين: المجال بيبان جاي من الشمال، فيبقى على المحور x سالب.
    final heading = Qibla.headingFromSensors(
      ax: 0,
      ay: 0,
      az: 9.81,
      mx: -30,
      my: 0,
      mz: -10,
    );
    expect(heading, isNotNull);
    expect(heading!, closeTo(90, 0.5));
  });

  test('قراءة صفرية ما تطلعش اتجاه', () {
    expect(
      Qibla.headingFromSensors(ax: 0, ay: 0, az: 0, mx: 0, my: 0, mz: 0),
      isNull,
    );
  });

  test('كل الاتجاهات تبقى في ٠–٣٦٠', () {
    for (var degrees = 0; degrees < 360; degrees += 11) {
      final radians = degrees * math.pi / 180;
      final heading = Qibla.headingFromSensors(
        ax: 0,
        ay: 0,
        az: 9.81,
        mx: 30 * math.sin(radians),
        my: 30 * math.cos(radians),
        mz: -10,
      );
      expect(heading, isNotNull);
      expect(heading!, inInclusiveRange(0, 360));
    }
  });
}

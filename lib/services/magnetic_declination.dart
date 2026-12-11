// الانحراف المغناطيسي: الفرق بين الشمال المغناطيسي (اللي بيقيسه حسّاس
// الجهاز) والشمال الحقيقي (اللي اتحسبت عليه زاوية الكعبة).
//
// R3-٤ (١١ ديسمبر ٢٠٢٦): الشاشة كانت بتقارن زاوية القبلة من الشمال الحقيقي
// بقراءة مغناطيسية من غير تصحيح. في رشيد الفرق ~+٤°، و٤° على مسافة ١٠٠٠ كم
// معناها ~٧٠ كم.
//
// النموذج: World Magnetic Model المرفق مع حزمة `geomag` (WMM-2015v2).
// الدقة المقارنة: النموذج الحالي (WMM-2025) بيدي في رشيد ~+٤٫٣°، والحزمة
// بتدي ~+٤٫٩°، يعني فرق أقل من درجة واحدة — مقبول لتصحيح اتجاه بوصلة.
import 'package:geomag/geomag.dart';

/// حساب الانحراف المغناطيسي بالدرجات (شرق موجب) لموقع معيّن.
class MagneticDeclination {
  const MagneticDeclination._();

  /// ذاكرة صغيرة: نفس الموقع في نفس اليوم بيرجّع نفس القيمة بدون حساب.
  static final Map<String, double> _cache = <String, double>{};

  static double at({
    required double latitude,
    required double longitude,
    DateTime? date,
  }) {
    final when = date ?? DateTime.now();
    final key = '${latitude.toStringAsFixed(3)},'
        '${longitude.toStringAsFixed(3)},'
        '${when.year}-${when.month}-${when.day}';
    final cached = _cache[key];
    if (cached != null) return cached;
    double value;
    try {
      final result = GeoMag().calculate(latitude, longitude, 0, when);
      value = result.dec;
    } catch (_) {
      // لو الحساب فشل لأي سبب: بدون تصحيح أحسن من تصحيح غلط.
      value = 0;
    }
    if (_cache.length > 32) _cache.clear();
    _cache[key] = value;
    return value;
  }

  /// الاتجاه الحقيقي = المغناطيسي + الانحراف (شرق موجب).
  static double trueHeading({
    required double magneticHeading,
    required double declination,
  }) {
    final heading = magneticHeading + declination;
    return heading % 360 < 0 ? heading % 360 + 360 : heading % 360;
  }
}

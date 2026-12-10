import 'dart:math' as math;

/// اتجاه القبلة: حساب نقي بلا أي اعتماد على المنصة.
///
/// الكعبة عند ٢١٫٤٢٢٤٧٧٩ شمالًا و٣٩٫٨٢٥١٨٣٢ شرقًا (إحداثيات مشروع مكة
/// المكرمة المعلنة في خرائط OpenStreetMap، وهي إحداثيات معروفة عامة).
class Qibla {
  const Qibla._();

  static const double kaabaLatitude = 21.4224779;
  static const double kaabaLongitude = 39.8251832;

  /// زاوية الكعبة من الشمال الحقيقي عند موقع معيّن، بالدرجات (٠–٣٦٠).
  static double bearingToKaaba({
    required double latitude,
    required double longitude,
  }) {
    final phi1 = _rad(latitude);
    final phi2 = _rad(kaabaLatitude);
    final deltaLambda = _rad(kaabaLongitude - longitude);
    final y = math.sin(deltaLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(deltaLambda);
    return (_deg(math.atan2(y, x)) + 360) % 360;
  }

  /// فرق الزاوية بين اتجاه الكعبة واتجاه الجهاز: من -١٨٠ إلى ١٨٠.
  /// الموجب معناه «لف يمين»، والسالب «لف شمال».
  static double deviation({
    required double qiblaBearing,
    required double deviceHeading,
  }) {
    var diff = (qiblaBearing - deviceHeading) % 360;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    return diff;
  }

  /// هل الجهاز على القبلة (بهامش [tolerance] درجة)؟
  static bool isAligned(double deviation, {double tolerance = 5}) =>
      deviation.abs() <= tolerance;

  /// هل قراءة المغناطيسية معقولة؟ المجال الأرضي بين ~٢٠ و~٦٥ ميكروتسلا،
  /// وخارج المدى ده معناه تداخل معدني أو حاجة معايرة.
  static bool needsCalibration({
    required double mx,
    required double my,
    required double mz,
  }) {
    final magnitude = math.sqrt(mx * mx + my * my + mz * mz);
    return magnitude < 20 || magnitude > 65;
  }

  /// اتجاه الجهاز من قراءتي التسارع والمغناطيسية، مع تعويض ميل الجهاز.
  ///
  /// الحساب: نستخرج الميل والدوران من التسارع، ثم ندير متجه المغناطيسية على
  /// المستوى الأفقي، ونأخذ الزاوية من الشمال المغناطيسي. بيرجع null لو
  /// القراءات ما تكفيش.
  static double? headingFromSensors({
    required double ax,
    required double ay,
    required double az,
    required double mx,
    required double my,
    required double mz,
  }) {
    final normA = math.sqrt(ax * ax + ay * ay + az * az);
    if (normA < 1e-3) return null;
    final roll = math.atan2(ay, az);
    final pitch = math.atan2(-ax, math.sqrt(ay * ay + az * az));
    final xh = mx * math.cos(pitch) +
        my * math.sin(roll) * math.sin(pitch) +
        mz * math.cos(roll) * math.sin(pitch);
    final yh = my * math.cos(roll) - mz * math.sin(roll);
    if (xh.abs() < 1e-6 && yh.abs() < 1e-6) return null;
    final heading = _deg(math.atan2(-xh, yh));
    return (heading + 360) % 360;
  }

  static double _rad(double degrees) => degrees * math.pi / 180;

  static double _deg(double radians) => radians * 180 / math.pi;
}

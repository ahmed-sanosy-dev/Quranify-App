import 'dart:math' as math;

import 'package:adhan_dart/adhan_dart.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// الصلوات الخمس اللي بيظهر لها وقت وتنبيه.
enum PrayerName { fajr, dhuhr, asr, maghrib, isha }

extension PrayerNameLabel on PrayerName {
  String get arabic => switch (this) {
        PrayerName.fajr => 'الفجر',
        PrayerName.dhuhr => 'الظهر',
        PrayerName.asr => 'العصر',
        PrayerName.maghrib => 'المغرب',
        PrayerName.isha => 'العشاء',
      };

  Prayer get adhanPrayer => switch (this) {
        PrayerName.fajr => Prayer.fajr,
        PrayerName.dhuhr => Prayer.dhuhr,
        PrayerName.asr => Prayer.asr,
        PrayerName.maghrib => Prayer.maghrib,
        PrayerName.isha => Prayer.isha,
      };
}

/// مدينة جاهزة بإحداثياتها (المستخدم في رشيد، والقاهرة والإسكندرية أقرب
/// المراكز الكبيرة، والباقي مدن مصرية شائعة).
class PrayerCity {
  const PrayerCity(this.nameAr, this.latitude, this.longitude);

  final String nameAr;
  final double latitude;
  final double longitude;

  static const List<PrayerCity> presets = <PrayerCity>[
    PrayerCity('رشيد', 31.4044, 30.4164),
    PrayerCity('الإسكندرية', 31.2001, 29.9187),
    PrayerCity('القاهرة', 30.0444, 31.2357),
    PrayerCity('طنطا', 30.7865, 31.0004),
    PrayerCity('المنصورة', 31.0409, 31.3785),
    PrayerCity('أسيوط', 27.1809, 31.1837),
    PrayerCity('أسوان', 24.0889, 32.8998),
    // R3-٥: القايمة كانت ٧ مدن بس. دي مدن مصرية إضافية بإحداثياتها.
    PrayerCity('المنيا', 28.1099, 30.7503),
    PrayerCity('سوهاج', 26.5591, 31.6957),
    PrayerCity('قنا', 26.1551, 32.7160),
    PrayerCity('الأقصر', 25.6872, 32.6396),
    PrayerCity('البحر الأحمر (الغردقة)', 27.2579, 33.8116),
    PrayerCity('شرم الشيخ', 27.9158, 34.3300),
    PrayerCity('بورسعيد', 31.2653, 32.3019),
    PrayerCity('الإسماعيلية', 30.5965, 32.2715),
    PrayerCity('السويس', 29.9668, 32.5498),
    PrayerCity('دمياط', 31.4165, 31.8133),
    PrayerCity('كفر الشيخ', 31.1107, 30.9388),
    PrayerCity('الزقازيق', 30.5877, 31.5020),
    PrayerCity('بنها', 30.4660, 31.1848),
    PrayerCity('الفيوم', 29.3084, 30.8428),
    PrayerCity('بني سويف', 29.0661, 31.0994),
    PrayerCity('مرسى مطروح', 31.3543, 27.2373),
    PrayerCity('السلوم', 31.5546, 25.1560),
    PrayerCity('حلايب', 22.2222, 36.6480),
  ];
}

/// نص العدّاد التنازلي: «٢ ساعة و٥ دقايق»، «١٢ دقيقة»، «أقل من دقيقة».
/// عيب R3-٤: الشاشة كانت بتعرض الوقت بس من غير عدّاد.
String countdownLabel(Duration remaining) {
  if (remaining.isNegative) return 'دقيقة';
  final hours = remaining.inHours;
  final minutes = remaining.inMinutes % 60;
  if (hours == 0 && minutes == 0) return 'أقل من دقيقة';
  if (hours == 0) return '${arabicDigits(minutes)} دقيقة';
  if (minutes == 0) return '${arabicDigits(hours)} ساعة';
  return '${arabicDigits(hours)} ساعة و${arabicDigits(minutes)} دقيقة';
}

/// أقرب مدينة من القايمة لإحداثيات معيّنة (R3-١: GPS).
///
/// المسافة بمعادلة haversine بالميل، والقايمة مصرية كلها فالدقة كافية
/// لاختيار أقرب مدينة، والتوقيت بعدها بيتحسب على إحداثيات المدينة نفسها.
PrayerCity nearestCity(double latitude, double longitude) {
  PrayerCity? best;
  var bestDistance = double.infinity;
  for (final city in PrayerCity.presets) {
    final distance = _distanceKm(
      latitude,
      longitude,
      city.latitude,
      city.longitude,
    );
    if (distance < bestDistance) {
      bestDistance = distance;
      best = city;
    }
  }
  return best ?? PrayerCity.presets.first;
}

double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
  const earthRadius = 6371.0;
  final dLat = _radians(lat2 - lat1);
  final dLon = _radians(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

/// المسافة بالكيلومتر بين نقطتين (نفس معادلة `nearestCity`).
double distanceKmBetween(double lat1, double lon1, double lat2, double lon2) =>
    _distanceKm(lat1, lon1, lat2, lon2);

/// عتبة «موقع دقيق» بالمتر، مقاسة على `Position.accuracy` اللي النظام بيبلّغ
/// بيها. أوسع من كده معناه إن الجهاز (أو إذن الموقع التقريبي) مش عارف مكانك
/// بدقة، وبنقول ده صريح بدل ما نوهم المستخدم.
///
/// ملاحظة: أندرويد بيسمح للمستخدم يمنح «موقع تقريبي» حتى لو طلبنا دقيق،
/// ومفيش في `geolocator` علم مباشر للإذن التقريبي. القياس المتاح هو نصف قطر
/// الدقة نفسه، وهو اللي بنعتمد عليه.
const double kPreciseAccuracyMeters = 100;

/// من أين جاءت الإحداثيات اللي المواقيت بتتحسب بيها.
enum PrayerCoordinateSource { preciseFix, approximateFix, manual }

/// نص الدقة بالعربي من `Position.accuracy` بالمتر.
String accuracyTextAr(double? accuracyMeters) {
  if (accuracyMeters == null) return 'الدقة مش معلومة';
  if (accuracyMeters <= kPreciseAccuracyMeters) {
    return 'دقيق ± ${arabicDigits(accuracyMeters.round())} متر';
  }
  if (accuracyMeters < 1000) {
    return 'تقريبي ± ${arabicDigits(accuracyMeters.round())} متر';
  }
  return 'تقريبي ± ${arabicDigits((accuracyMeters / 1000).round())} كم';
}

/// الإحداثيات المستخدمة في الحساب، مع مصدرها.
///
/// عيب (أحمد، ١٢ ديسمبر ٢٠٢٦): الشاشة كانت بتقول «موقعك اتحدد · أقرب مدينة:
/// طنطا» وتحت الإحداثيات. الاسم كان بياخد مكان الإحداثيات، والمستخدم ما كانش
/// عارف هو بيتحسب على إيه ولا الدقة قد إيه. هنا المصدر والإحداثيات والدقة
/// تلات حقول منفصلة، والإحداثيات المعروضة هي نفسها اللي الحساب بيستخدمها:
/// الدقيق بست خانات، والتقريبي بتلات خانات (نحو ١١٠ متر، جوّه هامش الخطأ
/// أصلًا)، والمكان المقرّب اسم منفصل مش بديل عن الإحداثيات.
class PrayerCoordinates {
  const PrayerCoordinates({
    required this.source,
    required this.latitude,
    required this.longitude,
    this.accuracyMeters,
    this.placeName,
    this.placeDistanceKm,
  });

  final PrayerCoordinateSource source;
  final double latitude;
  final double longitude;
  final double? accuracyMeters;

  /// اسم المكان المقرّب من نفس النقطة (من قايمة التطبيق)، أو المدينة المختارة.
  final String? placeName;

  /// بُعد الاسم المقرّب عن النقطة المستخدمة، عشان الرقم ما يبقاش ادعاء.
  final double? placeDistanceKm;

  /// هل الإحداثيات جاية من الجهاز؟
  bool get fromDevice => source != PrayerCoordinateSource.manual;

  int get _decimals => switch (source) {
        PrayerCoordinateSource.preciseFix => 6,
        PrayerCoordinateSource.approximateFix => 3,
        PrayerCoordinateSource.manual => 6,
      };

  String get coordinatesLabel => '${latitude.toStringAsFixed(_decimals)}، '
      '${longitude.toStringAsFixed(_decimals)}';

  String get sourceLabel => switch (source) {
        PrayerCoordinateSource.preciseFix => 'موقع الجهاز · دقيق',
        PrayerCoordinateSource.approximateFix => 'موقع الجهاز · تقريبي',
        PrayerCoordinateSource.manual => 'مدينة يدوية',
      };

  String get accuracyLabel => accuracyTextAr(accuracyMeters);

  String get placeRowLabel =>
      fromDevice ? 'أقرب اسم مدينة في قايمة التطبيق' : 'المدينة المختارة';

  String get placeLabel {
    final name = placeName;
    if (name == null) return 'مش معروف';
    final distance = placeDistanceKm;
    if (!fromDevice || distance == null) return name;
    return '$name · على ${arabicDigits(distance.round())} كم';
  }

  /// سطر واحد كامل، للرسالة اللي بتظهر بعد تحديد الموقع.
  String get summaryLine => fromDevice
      ? '$sourceLabel ($accuracyLabel) · $coordinatesLabel'
      : '$sourceLabel: $placeLabel';
}

/// إحداثيات جاية من الجهاز. [accuracyMeters] هو `Position.accuracy`.
PrayerCoordinates deviceCoordinates(
  double latitude,
  double longitude,
  double? accuracyMeters,
) {
  final precise =
      accuracyMeters != null && accuracyMeters <= kPreciseAccuracyMeters;
  final decimals = precise ? 6 : 3;
  final lat = double.parse(latitude.toStringAsFixed(decimals));
  final lon = double.parse(longitude.toStringAsFixed(decimals));
  final city = nearestCity(lat, lon);
  return PrayerCoordinates(
    source: precise
        ? PrayerCoordinateSource.preciseFix
        : PrayerCoordinateSource.approximateFix,
    latitude: lat,
    longitude: lon,
    accuracyMeters: accuracyMeters,
    placeName: city.nameAr,
    placeDistanceKm: distanceKmBetween(lat, lon, city.latitude, city.longitude),
  );
}

/// إحداثيات كتبها المستخدم بنفسه أو مدينة مختارة من القايمة.
PrayerCoordinates manualCoordinates(
  PrayerCity city, {
  double? latitude,
  double? longitude,
}) {
  final lat = latitude ?? city.latitude;
  final lon = longitude ?? city.longitude;
  final name = (latitude == null && longitude == null)
      ? city.nameAr
      : nearestCity(lat, lon).nameAr;
  return PrayerCoordinates(
    source: PrayerCoordinateSource.manual,
    latitude: lat,
    longitude: lon,
    placeName: name,
  );
}

/// طريقة الحساب المعروضة في الشاشة، مربوطة بطريقة adhan_dart.
enum PrayerMethod {
  egyptian,
  ummAlQura,
  muslimWorldLeague,
  karachi,
  northAmerica;

  String get arabic => switch (this) {
        PrayerMethod.egyptian => 'الهيئة المصرية العامة للمساحة',
        PrayerMethod.ummAlQura => 'أم القرى (مكة)',
        PrayerMethod.muslimWorldLeague => 'رابطة العالم الإسلامي',
        PrayerMethod.karachi => 'جامعة العلوم الإسلامية (كراتشي)',
        PrayerMethod.northAmerica => 'أمريكا الشمالية (ISNA)',
      };

  CalculationParameters get parameters => switch (this) {
        PrayerMethod.egyptian => CalculationMethodParameters.egyptian(),
        PrayerMethod.ummAlQura => CalculationMethodParameters.ummAlQura(),
        PrayerMethod.muslimWorldLeague =>
          CalculationMethodParameters.muslimWorldLeague(),
        PrayerMethod.karachi => CalculationMethodParameters.karachi(),
        PrayerMethod.northAmerica => CalculationMethodParameters.northAmerica(),
      };
}

/// المذهب في وقت العصر (الجمهور أو الحنفي).
enum AsrMadhab {
  standard,
  hanafi;

  String get arabic =>
      this == AsrMadhab.hanafi ? 'الحنفي' : 'الجمهور (الشافعي ومالك وأحمد)';

  Madhab get madhab => this == AsrMadhab.hanafi ? Madhab.hanafi : Madhab.shafi;
}

/// حساب مواقيت الصلاة ليوم معيّن بلا إنترنت.
class PrayerCalculator {
  const PrayerCalculator._();

  static bool _timeZonesReady = false;

  /// يجهّز قاعدة المناطق الزمنية مرة واحدة (متزامن ورخيص). بننده عليه من
  /// [labelIn] نفسها، لأن الاعتماد على إن حد جهّزها قبل كده كان بيخلّي
  /// التحويل يفشل فيسقط في صمت على توقيت الجهاز — وده بالظبط اللي خلّى
  /// الودجت يعرض ١:٠٤ ص والشاشة ٤:٠٤ ص (١٦ ديسمبر ٢٠٢٦).
  static void _ensureTimeZones() {
    if (_timeZonesReady) return;
    tzdata.initializeTimeZones();
    _timeZonesReady = true;
  }

  /// يجهّز قاعدة المناطق الزمنية مرة واحدة، ويضبط منطقة الجهاز لو الإعدادات
  /// بتسمح (في الاختبارات بيفضل UTC أو اللي الاختبار بيحدده).
  static Future<void> configureTimeZone() async {
    _ensureTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(name.identifier));
    } catch (_) {
      // لو تعذّر اسم المنطقة **منسيبش `tz.local` على UTC**.
      //
      // قبل كده كنا بنسكت، و`tz.local` بيفضل UTC افتراضيًا، فالمواقيت
      // و«القادمة» بيتزحزحوا بفرق منطقة الجهاز وبلا أي رسالة للمستخدم —
      // في تطبيق أذان ده أسوأ فشل ممكن. بنبني منطقة بفرق الجهاز الفعلي.
      useDeviceOffsetTimeZone();
    }
  }

  /// منطقة زمنية بفرق توقيت الجهاز الحالي، بدل ما نسيب UTC.
  ///
  /// الفرق مقروء من `DateTime.now()` وقت النداء، فمفيش DST تاريخي — وده
  /// كفاية لتحديد «الصلاة القادمة» على مدى يوم واحد.
  static void useDeviceOffsetTimeZone() {
    final offsetMs = DateTime.now().timeZoneOffset.inMilliseconds;
    final location = tz.Location(
      'device-offset',
      const <int>[tz.minTime],
      const <int>[0],
      <tz.TimeZone>[
        tz.TimeZone(Duration(milliseconds: offsetMs),
            isDst: false, abbreviation: 'LOCAL'),
      ],
    );
    tz.setLocalLocation(location);
  }

  /// يحوّل لحظة UTC من المكتبة إلى التوقيت المحلي. لو قاعدة المناطق ما
  /// اتجهّزتش بعد، بيرجع لتوقيت الجهاز بدل ما يفشل.
  static DateTime _toLocal(DateTime time) {
    try {
      return tz.TZDateTime.from(time, tz.local);
    } catch (_) {
      return time.toLocal();
    }
  }

  /// المواقيت مرتبة، وكلها بالتوقيت المحلي للجهاز.
  static Map<PrayerName, DateTime> timesFor({
    required PrayerCity city,
    required DateTime date,
    required PrayerMethod method,
    required AsrMadhab madhab,
  }) =>
      timesAt(
        latitude: city.latitude,
        longitude: city.longitude,
        date: date,
        method: method,
        madhab: madhab,
      );

  /// نفس الحساب لكن بإحداثيات جهاز المستخدم مباشرة (R3-١: «موقعي»).
  static Map<PrayerName, DateTime> timesAt({
    required double latitude,
    required double longitude,
    required DateTime date,
    required PrayerMethod method,
    required AsrMadhab madhab,
  }) {
    final parameters = method.parameters..madhab = madhab.madhab;
    final times = PrayerTimes(
      coordinates: Coordinates(latitude, longitude),
      date: DateTime(date.year, date.month, date.day, 12),
      calculationParameters: parameters,
      precision: true,
    );
    // المكتبة بترجّع لحظات UTC؛ بنحوّلها للتوقيت المحلي قبل العرض والجدولة.
    return <PrayerName, DateTime>{
      PrayerName.fajr: _toLocal(times.fajr),
      PrayerName.dhuhr: _toLocal(times.dhuhr),
      PrayerName.asr: _toLocal(times.asr),
      PrayerName.maghrib: _toLocal(times.maghrib),
      PrayerName.isha: _toLocal(times.isha),
    };
  }

  /// الشروق: مش صلاة ومش له أذان ولا تظليل، لكنه بيتعرض في صف المواقيت
  /// (ترتيب RTL في الودجت: الفجر · الشروق · الظهر · العصر · المغرب · العشاء).
  static DateTime sunriseAt({
    required double latitude,
    required double longitude,
    required DateTime date,
    required PrayerMethod method,
  }) {
    final times = PrayerTimes(
      coordinates: Coordinates(latitude, longitude),
      date: DateTime(date.year, date.month, date.day, 12),
      calculationParameters: method.parameters,
      precision: true,
    );
    return _toLocal(times.sunrise);
  }

  /// الصلاة الجاية بعد [now] في يومها، أو فجر بكرة لو خلص اليوم.
  static ({PrayerName name, DateTime at})? nextPrayer({
    required PrayerCity city,
    required DateTime now,
    required PrayerMethod method,
    required AsrMadhab madhab,
  }) =>
      nextPrayerAt(
        latitude: city.latitude,
        longitude: city.longitude,
        now: now,
        method: method,
        madhab: madhab,
      );

  /// نفس السؤال بإحداثيات جهاز المستخدم (R3-١).
  static ({PrayerName name, DateTime at})? nextPrayerAt({
    required double latitude,
    required double longitude,
    required DateTime now,
    required PrayerMethod method,
    required AsrMadhab madhab,
  }) {
    final today = timesAt(
      latitude: latitude,
      longitude: longitude,
      date: now,
      method: method,
      madhab: madhab,
    );
    final ordered = PrayerName.values;
    for (final name in ordered) {
      final at = today[name]!;
      if (at.isAfter(now)) return (name: name, at: at);
    }
    final tomorrow = timesAt(
      latitude: latitude,
      longitude: longitude,
      date: now.add(const Duration(days: 1)),
      method: method,
      madhab: madhab,
    );
    return (name: PrayerName.fajr, at: tomorrow[PrayerName.fajr]!);
  }

  /// نص الوقت بصيغة ١٢ ساعة بالعربية: «٥:١٢ ص».
  /// وقت الصلاة كنص عربي-هندي.
  ///
  /// ١٥ ديسمبر ٢٠٢٦: كان بيرجّع `2:37 م` بأرقام لاتينية جنب «باقي ٢ ساعة
  /// و٣٧ دقيقة» في نفس السطر. قرار المستخدم: عربي-هندي في كل الواجهة.
  static String label(DateTime at) {
    final isPm = at.hour >= 12;
    final h12 = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final mm = at.minute.toString().padLeft(2, '0');
    return arabicDigits('$h12:$mm ${isPm ? 'م' : 'ص'}');
  }

  /// منطقة توقيت العرض: المواقيت محسوبة لمصر، فبتتعرض بتوقيت مصر حتى لو
  /// جهاز المستخدم في توقيت تاني (R3-١).
  static const String egyptZone = 'Africa/Cairo';

  /// نفس [label] لكن في منطقة زمنية محددة. [at] لحظة مطلقة، فبتحويلها للمنطقة
  /// بنعرض الساعة الصح في المكان ده.
  static String labelIn(DateTime at, {String? zone}) {
    if (zone == null) return label(at);
    _ensureTimeZones();
    try {
      return label(tz.TZDateTime.from(at, tz.getLocation(zone)));
    } catch (_) {
      return label(at);
    }
  }
}

/// أصوات تنبيه الصلاة: نغمات مولّدة داخل التطبيق (بلا أي ترخيص خارجي).
/// أصوات التنبيه المتاحة.
///
/// كل قيمة بتشيل اسم ملفها في `res/raw` واسمها العربي، وقائمة الاختيار في
/// الإعدادات بتلف على [values]، فإضافة صوت أذان جديد (ملف مرخّص في `res/raw`)
/// = قيمة جديدة هنا بس. الصوت اللي جاي من بره محتاج سطر إسناد في شاشة
/// «عن التطبيق» لما تتعمل.
///
/// **الافتراضي [makkah]** مش نغمة: اللي بيفعّل الأذان لازم يسمع أذان. أول
/// أربع قيم أذان مسجّل، والتلاتة اللي بعدها نغمات قصيرة لللي عايز تنبيه بس.
enum PrayerSound {
  makkah('adhan_makkah', 'أذان مكة', adhan: true),
  madinah('adhan_madinah', 'أذان المدينة', adhan: true),
  classic('adhan_classic', 'أذان كلاسيكي', adhan: true),
  fajr('adhan_fajr', 'أذان الفجر', adhan: true),
  soft('tone_soft', 'هادي'),
  chime('tone_chime', 'جرس'),
  alert('tone_alert', 'تنبيه');

  const PrayerSound(this.resource, this.arabic, {this.adhan = false});

  /// الافتراضي أذان مكة، والاحتياطي برضه أذان مكة: لو الاسم المحفوظ مش
  /// معروف (نسخة قديمة أو قيمة اتشالت) المستخدم يسمع أذان، مش نغمة تنبيه.
  ///
  /// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي على test10): كان `soft`، فأول تفعيل
  /// للأذان على تثبيت نضيف كان بيعمل قناة `adhan` بـ`tone_soft` والإشعارات
  /// كمان — يعني «فعّلت الأذان وسمعت نغمة».
  static const PrayerSound fallback = makkah;

  /// اسم الملف في `android/app/src/main/res/raw` **بدون امتداد**: أندرويد
  /// بيحل الاسم للملف، فتغيير الصيغة (m4a ↔ ogg) استبدال ملف مش تغيير كود.
  final String resource;
  final String arabic;

  /// صوت أذان مسجّل من مصدر خارجي، وإسناده مكتوب في شاشة «عن التطبيق».
  final bool adhan;
}

/// إعدادات مواقيت الصلاة: المدينة وطريقة الحساب والمذهب والصوت والتنبيهات.
class PrayerSettings extends ChangeNotifier {
  PrayerSettings({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String cityKey = 'prayerCity';
  static const String methodKey = 'prayerMethod';
  static const String madhabKey = 'prayerMadhab';
  static const String soundKey = 'prayerSound';

  /// علامة ترقية صوت التنبيه من النسخ اللي كان افتراضيها نغمة `soft`.
  static const String soundMigrationKey = 'prayerSoundMigratedV3';
  static const String enabledKey = 'prayerEnabled';

  /// R3-١: إحداثيات «موقعي» المحفوظة. وجودها معناه إن المواقيت تُحسب على
  /// موقع المستخدم مش على مدينة مختارة من القايمة.
  static const String latitudeKey = 'prayerLatitude';
  static const String longitudeKey = 'prayerLongitude';

  /// هل الإحداثيات المحفوظة جاية من الجهاز، ونصف قطر دقتها بالمتر.
  static const String locationFromDeviceKey = 'prayerLocationFromDevice';
  static const String accuracyKey = 'prayerLocationAccuracy';

  final Future<SharedPreferences> Function() _prefs;

  PrayerCity city = PrayerCity.presets.first;
  PrayerMethod method = PrayerMethod.egyptian;
  AsrMadhab madhab = AsrMadhab.standard;
  PrayerSound sound = PrayerSound.makkah;
  final Set<PrayerName> enabled = <PrayerName>{};

  /// إحداثيات «موقعي»؛ null معناه إن المستخدم مختار مدينة من القايمة.
  double? latitude;
  double? longitude;

  /// هل الإحداثيات المحفوظة جاية من الجهاز؟ (الإدخال اليدوي مش منها.)
  bool locationFromDevice = false;

  /// `Position.accuracy` بالمتر وقت تحديد الموقع، لو معروفة.
  double? accuracyMeters;

  /// الإحداثيات اللي المواقيت بتتحسب بيها فعلًا، مع مصدرها ودقتها.
  /// دي نفسها اللي بتتعرض في الشاشة، فمفيش فرق بين المعروض والمحسوب.
  PrayerCoordinates get coordinates {
    final lat = latitude;
    final lon = longitude;
    if (lat == null || lon == null) return manualCoordinates(city);
    if (locationFromDevice) return deviceCoordinates(lat, lon, accuracyMeters);
    return manualCoordinates(city, latitude: lat, longitude: lon);
  }

  /// هل المواقيت محسوبة على موقع الجهاز؟
  bool get usesLocation => latitude != null && longitude != null;

  /// هل المستخدم اختار المدينة بنفسه؟ `false` معناه إن دي قيمة افتراضية
  /// (أول تشغيل أو بعد رفض إذن الموقع) — والشاشة لازم تقول «افتراضي» مش
  /// «يدوي»، لأن الاتنين مش نفس الحكاية.
  bool cityWasChosen = false;

  /// المدينة المعروضة في الشاشة: أقرب مدينة للموقع لو «موقعي» متحدد، وإلا
  /// المدينة المختارة.
  PrayerCity get effectiveCity =>
      usesLocation ? nearestCity(latitude!, longitude!) : city;

  /// إحداثيات الحساب الفعلية: هي المعروضة بالظبط في صف «الإحداثيات
  /// المستخدمة».
  double get calculationLatitude => coordinates.latitude;
  double get calculationLongitude => coordinates.longitude;

  /// وصف مختصر للإحداثيات المحفوظة (يُعرض في صف «موقعي»).
  String get locationLabel => coordinates.summaryLine;

  Future<void> load() async {
    final prefs = await _prefs();
    final cityName = prefs.getString(cityKey);
    if (cityName != null) {
      for (final preset in PrayerCity.presets) {
        if (preset.nameAr == cityName) {
          city = preset;
          cityWasChosen = true;
        }
      }
    }
    method = PrayerMethod.values.firstWhere(
      (value) => value.name == prefs.getString(methodKey),
      orElse: () => PrayerMethod.egyptian,
    );
    madhab = AsrMadhab.values.firstWhere(
      (value) => value.name == prefs.getString(madhabKey),
      orElse: () => AsrMadhab.standard,
    );
    sound = PrayerSound.values.firstWhere(
      (value) => value.name == prefs.getString(soundKey),
      orElse: () => PrayerSound.fallback,
    );
    await _migrateLegacySoftSound(prefs);
    enabled
      ..clear()
      ..addAll(PrayerName.values.where((name) =>
          prefs.getStringList(enabledKey)?.contains(name.name) ?? false));
    final savedLatitude = prefs.getDouble(latitudeKey);
    final savedLongitude = prefs.getDouble(longitudeKey);
    if (savedLatitude != null && savedLongitude != null) {
      latitude = savedLatitude;
      longitude = savedLongitude;
      locationFromDevice = prefs.getBool(locationFromDeviceKey) ?? false;
      accuracyMeters = prefs.getDouble(accuracyKey);
    } else {
      latitude = null;
      longitude = null;
      locationFromDevice = false;
      accuracyMeters = null;
    }
    notifyListeners();
  }

  /// يحفظ إحداثيات «موقعي» فتشتغل بعد إعادة تشغيل التطبيق.
  ///
  /// [fromDevice] بتفرّق بين إحداثيات جاية من الجهاز وإحداثيات كتبها المستخدم،
  /// لأن الاتنين بيتعرضوا بمصدر مختلف.
  Future<void> setLocation(
    double newLatitude,
    double newLongitude, {
    bool fromDevice = false,
    double? accuracyMeters,
  }) async {
    latitude = newLatitude;
    longitude = newLongitude;
    locationFromDevice = fromDevice;
    this.accuracyMeters = fromDevice ? accuracyMeters : null;
    // المدينة تتحول لأقرب مدينة كمان حتى يبقى الاسم المعروض مفهومًا.
    city = nearestCity(newLatitude, newLongitude);
    notifyListeners();
    await _save();
  }

  /// يرجع للحساب على المدينة المختارة من القايمة.
  Future<void> clearLocation() async {
    latitude = null;
    longitude = null;
    locationFromDevice = false;
    accuracyMeters = null;
    notifyListeners();
    await _save();
  }

  Future<void> setCity(PrayerCity value) async {
    city = value;
    // المستخدم اختار بنفسه: من هنا الشاشة تقول «يدوي» مش «افتراضي».
    cityWasChosen = true;
    notifyListeners();
    await _save();
  }

  Future<void> setMethod(PrayerMethod value) async {
    method = value;
    notifyListeners();
    await _save();
  }

  Future<void> setMadhab(AsrMadhab value) async {
    madhab = value;
    notifyListeners();
    await _save();
  }

  /// ترقية صوت التنبيه من النسخ اللي كان افتراضيها نغمة `soft`.
  ///
  /// عيب (١٢ ديسمبر ٢٠٢٦): لحد test10 كان `PrayerSound.soft` هو الافتراضي،
  /// فأي حد فعّل الأذان عنده `prayerSound=soft` **محفوظ** — ده الافتراضي مش
  /// اختيار. لو سيبناها، الترقية بتعمل قناة `adhan_tone_soft` والنغمة تفضل
  /// هي اللي بترن بدل الأذان.
  ///
  /// بنحوّلها مرة واحدة لأذان مكة، والعلامة بتمنع التحويل بعد كده، فاختيار
  /// المستخدم لنغمة **بعد** الترقية بيتمسك زي ما هو.
  Future<void> _migrateLegacySoftSound(SharedPreferences prefs) async {
    if (prefs.getBool(soundMigrationKey) ?? false) return;
    if (prefs.getString(soundKey) == PrayerSound.soft.name) {
      sound = PrayerSound.makkah;
      await prefs.setString(soundKey, sound.name);
    }
    await prefs.setBool(soundMigrationKey, true);
  }

  Future<void> setSound(PrayerSound value) async {
    sound = value;
    notifyListeners();
    await _save();
  }

  Future<void> setEnabled(PrayerName name, bool value) async {
    if (value) {
      enabled.add(name);
    } else {
      enabled.remove(name);
    }
    notifyListeners();
    await _save();
  }

  Map<PrayerName, DateTime> today(DateTime now) => timesFor(now);

  /// مواقيت يوم معيّن على إحداثيات الحساب الحالية (موقع أو مدينة).
  /// الشروق على نفس إحداثيات الحساب الحالية.
  DateTime sunriseFor(DateTime day) => PrayerCalculator.sunriseAt(
        latitude: calculationLatitude,
        longitude: calculationLongitude,
        date: day,
        method: method,
      );

  Map<PrayerName, DateTime> timesFor(DateTime day) => PrayerCalculator.timesAt(
        latitude: calculationLatitude,
        longitude: calculationLongitude,
        date: day,
        method: method,
        madhab: madhab,
      );

  /// الصلاة الجاية على نفس إحداثيات الحساب.
  ({PrayerName name, DateTime at})? nextPrayer(DateTime now) =>
      PrayerCalculator.nextPrayerAt(
        latitude: calculationLatitude,
        longitude: calculationLongitude,
        now: now,
        method: method,
        madhab: madhab,
      );

  Future<void> _save() async {
    final prefs = await _prefs();
    await prefs.setString(cityKey, city.nameAr);
    await prefs.setString(methodKey, method.name);
    await prefs.setString(madhabKey, madhab.name);
    await prefs.setString(soundKey, sound.name);
    await prefs.setStringList(
        enabledKey, enabled.map((name) => name.name).toList());
    if (latitude != null && longitude != null) {
      await prefs.setDouble(latitudeKey, latitude!);
      await prefs.setDouble(longitudeKey, longitude!);
      await prefs.setBool(locationFromDeviceKey, locationFromDevice);
      final accuracy = accuracyMeters;
      if (accuracy == null) {
        await prefs.remove(accuracyKey);
      } else {
        await prefs.setDouble(accuracyKey, accuracy);
      }
    } else {
      await prefs.remove(latitudeKey);
      await prefs.remove(longitudeKey);
      await prefs.remove(locationFromDeviceKey);
      await prefs.remove(accuracyKey);
    }
  }
}

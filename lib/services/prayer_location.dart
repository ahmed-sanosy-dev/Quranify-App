import 'package:geolocator/geolocator.dart';
import 'package:quran_fi/services/prayer_times.dart';

/// حالة إذن الموقع كما نراها في التطبيق.
///
/// مستقلة عن `geolocator` حتى تُختبَر السياسة كلها بلا حزمة أصلية.
enum PrayerLocationPermission { granted, denied, deniedForever }

/// إحداثيات الجهاز.
///
/// [accuracyMeters] هو نصف قطر الدقة اللي النظام بيبلّغ عنه (`Position.accuracy`
/// في geolocator). من غيره ما نقدرش نقول إن الموقع دقيق: أندرويد بيسمح بإذن
/// «موقع تقريبي»، والفرق بينه وبين الدقيق بيظهر هنا.
class GeoFix {
  const GeoFix(this.latitude, this.longitude, {this.accuracyMeters});

  final double latitude;
  final double longitude;
  final double? accuracyMeters;
}

/// نتيجة محاولة تحديد الموقع.
enum PrayerLocationStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  failed,
}

class PrayerLocationResult {
  const PrayerLocationResult({
    required this.status,
    this.latitude,
    this.longitude,
    this.city,
    this.accuracyMeters,
  });

  final PrayerLocationStatus status;
  final double? latitude;
  final double? longitude;

  /// اسم مدينة من قايمة التطبيق قريبة من النقطة. معلومة منفصلة عن الإحداثيات،
  /// ومش بديل عنها.
  final PrayerCity? city;

  /// نصف قطر الدقة بالمتر كما بلّغ عنه الجهاز.
  final double? accuracyMeters;

  bool get hasFix => latitude != null && longitude != null;

  /// رسالة عربية واضحة للمستخدم في كل مسار.
  String get messageAr => switch (status) {
        // ممنوع نقول «أقرب مدينة» هنا: الاسم معلومة منفصلة في الشاشة، والمهم
        // في الرسالة هو مصدر الإحداثيات ودقتها.
        PrayerLocationStatus.granted =>
          'موقعك اتحدد · ${accuracyTextAr(accuracyMeters)}',
        PrayerLocationStatus.denied =>
          'من غير إذن الموقع مش هنعرف مدينتك. اختار مدينتك من القايمة، '
              'أو دوس «موقعي» تاني بعد ما تسمح بالموقع.',
        PrayerLocationStatus.deniedForever =>
          'إذن الموقع مرفوض نهائيًا. افتح إعدادات التطبيق واسمح بالموقع، '
              'أو اختار مدينتك من القايمة.',
        PrayerLocationStatus.serviceDisabled =>
          'خدمة الموقع مقفولة في الجهاز. اختار مدينتك من القايمة، أو شغّل '
              'الموقع وجرّب تاني.',
        PrayerLocationStatus.failed =>
          'معرفناش نحدد موقعك دلوقتي. اختار مدينتك من القايمة، أو جرّب تاني.',
      };
}

/// مصدر الإحداثيات: التنفيذ الحقيقي بـ`geolocator`، والاختبارات بتحقن بديلًا.
abstract class LocationSource {
  Future<bool> isServiceEnabled();

  Future<PrayerLocationPermission> checkPermission();

  Future<PrayerLocationPermission> requestPermission();

  Future<GeoFix?> currentPosition();

  /// يفتح شاشة إعدادات التطبيق (مسار «الإذن مرفوض نهائيًا»).
  Future<bool> openAppSettings();
}

/// التنفيذ الحقيقي على أندرويد وiOS والويب.
class GeolocatorLocationSource implements LocationSource {
  const GeolocatorLocationSource();

  PrayerLocationPermission _map(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse =>
          PrayerLocationPermission.granted,
        LocationPermission.deniedForever =>
          PrayerLocationPermission.deniedForever,
        LocationPermission.denied ||
        LocationPermission.unableToDetermine =>
          PrayerLocationPermission.denied,
      };

  @override
  Future<bool> isServiceEnabled() async {
    try {
      return await Geolocator.isLocationServiceEnabled();
    } catch (_) {
      // على الويب مفيش «خدمة موقع» منفصلة نقدر نسألها.
      return true;
    }
  }

  @override
  Future<PrayerLocationPermission> checkPermission() async =>
      _map(await Geolocator.checkPermission());

  @override
  Future<PrayerLocationPermission> requestPermission() async =>
      _map(await Geolocator.requestPermission());

  @override
  Future<GeoFix?> currentPosition() async {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 20),
      ),
    );
    return GeoFix(
      position.latitude,
      position.longitude,
      accuracyMeters: position.accuracy,
    );
  }

  @override
  Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}

/// يطلب الإذن، يجيب الإحداثيات، ويحوّلها لأقرب مدينة من مدن القايمة.
class PrayerLocation {
  PrayerLocation({LocationSource? source})
      : _source = source ?? const GeolocatorLocationSource();

  final LocationSource _source;

  Future<PrayerLocationResult> locate() async {
    if (!await _source.isServiceEnabled()) {
      return const PrayerLocationResult(
          status: PrayerLocationStatus.serviceDisabled);
    }
    var permission = await _source.checkPermission();
    if (permission == PrayerLocationPermission.denied) {
      permission = await _source.requestPermission();
    }
    switch (permission) {
      case PrayerLocationPermission.deniedForever:
        return const PrayerLocationResult(
            status: PrayerLocationStatus.deniedForever);
      case PrayerLocationPermission.denied:
        return const PrayerLocationResult(status: PrayerLocationStatus.denied);
      case PrayerLocationPermission.granted:
        break;
    }
    try {
      final fix = await _source.currentPosition();
      if (fix == null) {
        return const PrayerLocationResult(status: PrayerLocationStatus.failed);
      }
      return PrayerLocationResult(
        status: PrayerLocationStatus.granted,
        latitude: fix.latitude,
        longitude: fix.longitude,
        city: nearestCity(fix.latitude, fix.longitude),
        accuracyMeters: fix.accuracyMeters,
      );
    } catch (_) {
      return const PrayerLocationResult(status: PrayerLocationStatus.failed);
    }
  }

  /// يفتح إعدادات التطبيق من داخل مسار الرفض النهائي.
  Future<bool> openAppSettings() => _source.openAppSettings();
}

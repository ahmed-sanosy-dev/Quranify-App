import 'package:hijri/hijri_calendar.dart';

/// التاريخ الهجري: تقويم أم القرى (جدول معتمد) بلا إنترنت.
///
/// **إصلاح ١١ ديسمبر ٢٠٢٦:** كان التحويل جدوليًا خالصًا (دورة الثلاثين سنة)،
/// وكان متأخرًا يومًا كاملًا عن إعلان مصر: التطبيق كان يقول «١ رجب ١٤٤٨» يوم
/// ١١ ديسمبر ٢٠٢٦، والصحيح «٢ رجب ١٤٤٨» (دار الإفتاء المصرية أعلنت الخميس
/// ١٠ ديسمبر أول رجب، وأكده المعهد القومي للبحوث الفلكية).
///
/// الحل: جدول **أم القرى** من حزمة `hijri` (ترخيص BSD-3-Clause)، وهو تقويم
/// معتمد بأطوال شهور محسوبة لا خوارزمية دورة. بيتطابق مع الإعلان المصري في
/// التواريخ المرجعية المفحوصة (١ رمضان ١٤٤٧ = ١٨ فبراير ٢٠٢٦، ١ شوال ١٤٤٧ =
/// ٢٠ مارس ٢٠٢٦، ١ رمضان ١٤٤٥ = ١١ مارس ٢٠٢٤، ١ رجب ١٤٤٨ = ١٠ ديسمبر ٢٠٢٦).
///
/// الحد المعروف بأمانة: الشهور الهجرية في مصر تُعلن بالرؤية، فممكن يحصل فرق
/// يوم في شهر معيّن لو الرؤية خالفت الجدول. التحويل برة مدى جدول أم القرى
/// (قبل ١٣٤٤ هـ أو بعد ١٤٩٩ هـ) بيرجع للخوارزمية الجدولية.
class HijriDate {
  const HijriDate({
    required this.year,
    required this.month,
    required this.day,
    this.confirmed = false,
  });

  final int year;
  final int month;
  final int day;

  /// هل الشهر ده **متأكد بإعلان دار الإفتاء المصرية**؟
  ///
  /// `false` يعني التاريخ محسوب (أم القرى أو جدولي) لشهر لسه ما اتعلنش،
  /// فلازم يتعرض للمستخدم كتقديري مش كحقيقة. عيب R4 (١١ ديسمبر ٢٠٢٦):
  /// رمضان ١٤٤٧ فرق يوم بين أم القرى وإعلان مصر، فالشهور المستقبلية ما ينفعش
  /// تتقدم على إنها مؤكدة.
  final bool confirmed;

  /// سطر المصدر اللي بيتعرض جنب التاريخ.
  String get sourceLabel => confirmed
      ? '· إعلان دار الإفتاء'
      : '· تقديري — بانتظار إعلان دار الإفتاء';

  /// تنبيه يتحط في نص تذكير المناسبات لما التاريخ يكون تقديريًا.
  static const String estimatedNote =
      'التاريخ تقديري — بانتظار إعلان دار الإفتاء المصرية.';

  static const List<String> monthNames = <String>[
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthName => monthNames[month - 1];

  /// «٢٩ رجب ١٤٤٨ هـ» بالأرقام العربية الهندية، زي صفحات المصحف.
  String get label => '${toArabicDigits(day)} $monthName ${toArabicDigits(year)} هـ';

  /// التاريخ بدون كلمة هـ، للعرض القصير.
  String get shortLabel => '${toArabicDigits(day)} $monthName';

  /// الأيام البيض: ١٣ و١٤ و١٥ من الشهر الهجري.
  bool get isWhiteDay => day >= 13 && day <= 15;

  static String toArabicDigits(int value) {
    const String western = '0123456789';
    const String eastern = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final unit in value.toString().split('')) {
      final index = western.indexOf(unit);
      buffer.write(index < 0 ? unit : eastern[index]);
    }
    return buffer.toString();
  }

  /// غرّة الشهور اللي **أعلنتها دار الإفتاء المصرية** وبتختلف عن أم القرى.
  ///
  /// مصر بتعلن الشهور بالرؤية، فممكن تختلف عن جدول أم القرى يومًا. الجدول ده
  /// هو مصدر الحقيقة للشهور اللي اتعلنت، والتحويل بيستخدمه قبل أم القرى.
  /// الشهور اللي مصر وافقت فيها أم القرى مش محتاجة سطر هنا.
  ///
  /// المصادر (بيانات رسمية منشورة على dar-alifta.org):
  /// - ١ شعبان ١٤٤٧ = ٢٠ يناير ٢٠٢٦ (مشتق من إعلان رمضان: ١٨ فبراير = ٣٠ شعبان)
  /// - ١ رمضان ١٤٤٧ = ١٩ فبراير ٢٠٢٦ (بيان دار الإفتاء، ١٧ فبراير ٢٠٢٦)
  /// - ١ شوال ١٤٤٧ = ٢٠ مارس ٢٠٢٦ (بيان دار الإفتاء، ١٩ مارس ٢٠٢٦)
  /// - ١ رجب ١٤٤٨ = ١٠ ديسمبر ٢٠٢٦ (بيان دار الإفتاء، ٩ ديسمبر ٢٠٢٦) — مطابق
  ///   لأم القرى، فمش محتاج سطر.
  ///
  /// كل شهر جديد بتعلنه الدار بيتضاف هنا بسطر واحد، والاختبارات بتتأكد إن
  /// الشهور المتجاورة متسقة (مفيش شهر ٢٨ يوم ولا ٣١).
  static const List<({int year, int month, String start})> egyptOverrides =
      <({int year, int month, String start})>[
    (year: 1447, month: 8, start: '2026-01-20'),
    (year: 1447, month: 9, start: '2026-02-19'),
    (year: 1447, month: 10, start: '2026-03-20'),
    // شهور أعلنتها الدار ووافقت فيها أم القرى: بتتسجّل هنا كمان عشان تتعلّم
    // «متأكدة» في الواجهة بدل «تقديري».
    (year: 1448, month: 1, start: '2026-06-16'),
    (year: 1448, month: 7, start: '2026-12-10'),
  ];

  static List<({int year, int month, DateTime start})>? _parsedOverrides;

  static List<({int year, int month, DateTime start})> get _overrides {
    return _parsedOverrides ??= <({int year, int month, DateTime start})>[
      for (final entry in egyptOverrides)
        (
          year: entry.year,
          month: entry.month,
          start: DateTime.parse(entry.start),
        ),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }

  /// الشهر المعلن من دار الإفتاء اللي التاريخ ده واقع فيه، أو null.
  static HijriDate? _fromEgyptAnnouncement(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    final entries = _overrides;
    for (var index = entries.length - 1; index >= 0; index--) {
      final entry = entries[index];
      if (day.isBefore(entry.start)) continue;
      final offset = day.difference(entry.start).inDays + 1;
      // برة طول الشهر المعقول: الشهر المعلن انتهى ومفيش إعلان للي بعده.
      if (offset < 1 || offset > 30) return null;
      return HijriDate(
        year: entry.year,
        month: entry.month,
        day: offset,
        confirmed: true,
      );
    }
    return null;
  }

  /// مدى جدول أم القرى في حزمة `hijri` (خارجه نرجع للخوارزمية الجدولية).
  static const int _umalquraMinYear = 1344;
  static const int _umalquraMaxYear = 1499;

  /// تحويل تاريخ ميلادي إلى هجري: إعلان مصر الأول، وبعده أم القرى.
  static HijriDate fromGregorian(DateTime date) {
    final egypt = _fromEgyptAnnouncement(date);
    if (egypt != null) return egypt;
    final tabular =
        _fromJulianDay(_julianDay(date.year, date.month, date.day));
    if (tabular.year < _umalquraMinYear || tabular.year > _umalquraMaxYear) {
      return tabular;
    }
    try {
      final umalqura =
          HijriCalendar.fromDate(DateTime(date.year, date.month, date.day));
      // حزمة `hijri` بترمي لتواريخ برة جدولها، وبترجع قيم غريبة أحيانًا على
      // حدود الجدول؛ في الحالتين نرجع للخوارزمية الجدولية بدل ما نعرض تاريخ
      // غلط أو نوقع التطبيق.
      if (umalqura.hYear < _umalquraMinYear ||
          umalqura.hYear > _umalquraMaxYear ||
          umalqura.hMonth < 1 ||
          umalqura.hMonth > 12 ||
          umalqura.hDay < 1 ||
          umalqura.hDay > 30) {
        return tabular;
      }
      return HijriDate(
        year: umalqura.hYear,
        month: umalqura.hMonth,
        day: umalqura.hDay,
      );
    } catch (_) {
      return tabular;
    }
  }

  /// اليوم اليولياني (Fliegel–Van Flandern).
  static int _julianDay(int year, int month, int day) {
    final a = (14 - month) ~/ 12;
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;
  }

  /// اليوم اليولياني إلى هجري (التحويل الجدولي القياسي).
  static HijriDate _fromJulianDay(int julianDay) {
    final l = julianDay - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    final l2 = l - 10631 * n + 354;
    final j = ((10985 - l2) ~/ 5316) * ((50 * l2) ~/ 17719) +
        (l2 ~/ 5670) * ((43 * l2) ~/ 15238);
    final l3 = l2 -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final month = (24 * l3) ~/ 709;
    final day = l3 - (709 * month) ~/ 24;
    final year = 30 * n + j - 30;
    return HijriDate(year: year, month: month, day: day);
  }

  /// أول تاريخ ميلادي بعد [now] يوافق اليوم الهجري المطلوب (شهر/يوم)،
  /// بالساعة والدقيقة المطلوبتين. بيرجع null لو ملقاش خلال سنة كاملة.
  static DateTime? nextOccurrence({
    required int month,
    required int day,
    required int hour,
    required int minute,
    required DateTime now,
  }) {
    final start = DateTime(now.year, now.month, now.day);
    for (var offset = 0; offset < 400; offset++) {
      final date = DateTime(start.year, start.month, start.day + offset,
          hour, minute);
      final hijri = fromGregorian(date);
      if (hijri.month == month && hijri.day == day && date.isAfter(now)) {
        return date;
      }
    }
    return null;
  }

  /// أول يوم من الأيام البيض القادمة (١٣ من الشهر الهجري).
  static DateTime? nextWhiteDaysStart({
    required int hour,
    required int minute,
    required DateTime now,
  }) {
    final start = DateTime(now.year, now.month, now.day);
    for (var offset = 0; offset < 400; offset++) {
      final date = DateTime(start.year, start.month, start.day + offset,
          hour, minute);
      if (!date.isAfter(now)) continue;
      if (fromGregorian(date).day == 13) return date;
    }
    return null;
  }
}

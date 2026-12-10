/// التاريخ الهجري: تحويل جدولي دقيق (تقويم الكويتي/الجدولي) بلا إنترنت.
///
/// إسناد الطريقة: خوارزمية التقويم الإسلامي الجدولي (دورة الثلاثين سنة)،
/// وهي نفس الطريقة المنشورة في المراجع الفلكية القياسية (Fliegel–Van Flandern
/// لليوم اليولياني، ثم تحويل جدولي إلى هجري). مفيش بيانات مسحوبة من أي مصدر
/// مرخّص، ومفيش حزمة خارجية.
///
/// دقّة التحويل: بتطابق أم القرى في التواريخ المرجعية المعلومة (١ رمضان ١٤٤٧ =
/// ١٨ فبراير ٢٠٢٦، و١ شوال ١٤٤٧ = ٢٠ مارس ٢٠٢٦، و١ رمضان ١٤٤٥ = ١١ مارس
/// ٢٠٢٤). الفرق ممكن يكون يومًا واحدًا عن الرؤية المحلية، والشاشة بتقول
/// «حساب جدولي» صراحةً.
class HijriDate {
  const HijriDate({required this.year, required this.month, required this.day});

  final int year;
  final int month;
  final int day;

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

  /// تحويل تاريخ ميلادي إلى هجري.
  static HijriDate fromGregorian(DateTime date) =>
      _fromJulianDay(_julianDay(date.year, date.month, date.day));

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

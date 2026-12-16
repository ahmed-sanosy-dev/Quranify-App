import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/services/prayer_times.dart';

/// بيانات ودجت المواقيت: الصلاة الجاية ووقتها وعدّادها وتاريخ اليوم الهجري.
///
/// الودجت الأصلي (RemoteViews) مش بيحسب حاجة: التطبيق بيحسب هنا ويكتب النتيجة
/// في الـprefs، والودجت بيرسمها ويعمل العدّاد بـ`Chronometer` (بيتحرك لوحده).
class WidgetPrayerData {
  const WidgetPrayerData({
    required this.hijri,
    required this.times,
    required this.next,
    required this.nextAt,
    required this.day,
    this.sunrise,
    this.tomorrow,
  });

  /// «١٣ جمادى الآخرة ١٤٤٨».
  final String hijri;

  /// مواقيت اليوم مرتبة.
  final Map<PrayerName, DateTime> times;

  /// الصلاة الجاية (بعد [WidgetPrayerData.now] اللي اتحسبت عليه).
  final PrayerName next;
  final DateTime nextAt;

  /// الشروق: خانة سادسة في الصف، بلا أذان وبلا تظليل، ومش داخل في حساب
  /// «الصلاة القادمة».
  final DateTime? sunrise;

  /// بيانات بكرة، بتتبعت مع بيانات النهارده.
  ///
  /// ليه: الودجت مابيقدرش يحسب مواقيت (الحساب في Dart)، فلو اليوم اتغيّر
  /// والتطبيق مقفول، كان بيفضل على بيانات امبارح ويخفي العدّاد لحد ما حد يفتح
  /// التطبيق (مقاس ١٦ ديسمبر: `day=2027-06-16 today=2027-06-17`). ببكرة
  /// محفوظة، الودجت بيقلب لوحده عند نص الليل.
  final WidgetPrayerData? tomorrow;

  /// مفتاح اليوم `yyyy-mm-dd` — الودجت بيقارنه بتاريخ الجهاز ويعرف إن البيانات
  /// قديمة لو التطبيق ما اتفتحش.
  final String day;

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// يختار الصلاة الجاية من مواقيت اليوم، ولو عدّينا العشاء يروح لفجر بكرة.
  static ({PrayerName name, DateTime at}) nextAfter(
    Map<PrayerName, DateTime> today,
    DateTime now,
  ) {
    for (final name in PrayerName.values) {
      final at = today[name];
      if (at != null && at.isAfter(now)) return (name: name, at: at);
    }
    // بعد العشاء: فجر اليوم اللي بعده بنفس المواقيت مطلوبة من المُنادي.
    final fajr = today[PrayerName.fajr];
    final tomorrow = fajr == null
        ? now.add(const Duration(hours: 8))
        : DateTime(fajr.year, fajr.month, fajr.day + 1, fajr.hour, fajr.minute);
    return (name: PrayerName.fajr, at: tomorrow);
  }

  factory WidgetPrayerData.from({
    required Map<PrayerName, DateTime> times,
    required DateTime now,
    required HijriDate hijri,
    DateTime? sunrise,
    WidgetPrayerData? tomorrow,
  }) {
    final next = nextAfter(times, now);
    return WidgetPrayerData(
      hijri: '${HijriDate.toArabicDigits(hijri.day)} '
          '${HijriDate.monthNames[hijri.month - 1]} '
          '${HijriDate.toArabicDigits(hijri.year)}',
      times: times,
      next: next.name,
      nextAt: next.at,
      day: dayKey(now),
      sunrise: sunrise,
      tomorrow: tomorrow,
    );
  }

  /// الحمولة اللي بتتبعت للـnative (المفاتيح مشتركة مع Kotlin).
  Map<String, Object> toMap() {
    final map = _block(prefix: '');
    final next = tomorrow;
    if (next != null) map.addAll(next._block(prefix: 'tomorrow_'));
    return map;
  }

  Map<String, Object> _block({required String prefix}) => <String, Object>{
        '${prefix}hijri': hijri,
        '${prefix}day': day,
        '${prefix}next_name': next.arabic,
        '${prefix}next_at': nextAt.millisecondsSinceEpoch,
        // النص الجاهز ١٢ ساعة بـص/م بأرقام عربية-هندية: الودجت بيرسمه زي ما
        // هو، فمصدر الصيغة واحد (Dart) ومفيش صيغتين بيتخالفوا.
        '${prefix}next_label': widgetLabel(nextAt),
        for (final name in PrayerName.values)
          '${prefix}time_${name.name}':
              times[name]?.millisecondsSinceEpoch ?? 0,
        for (final name in PrayerName.values)
          '${prefix}time_${name.name}_label': times[name] == null
              ? ''
              : widgetLabel(times[name]!),
        '${prefix}time_sunrise': sunrise?.millisecondsSinceEpoch ?? 0,
        '${prefix}time_sunrise_label':
            sunrise == null ? '' : widgetLabel(sunrise!),
      };

  /// وقت الصلاة في الودجت، بنفس توقيت الشاشة.
  ///
  /// عيب (١٦ ديسمبر ٢٠٢٦، مقاس): الجهاز على UTC والقاهرة +٣، فالودجت كان
  /// بيعرض ١:٠٤ ص والشاشة ٤:٠٤ ص لنفس اللحظة — والعدّاد صح في الاتنين، فالغلط
  /// كان بيبان مظبوط. الصيغة بقت بتتحسب في توقيت القاهرة زي صفحة المواقيت
  /// بالظبط، من نفس الدالة، فمفيش تنفيذ تاني.
  static String widgetLabel(DateTime at) =>
      PrayerCalculator.labelIn(at, zone: PrayerCalculator.egyptZone);

  /// الوقت بصيغة ١٢ ساعة بـص/م بأرقام عربية-هندية: «٥:٠٣ ص».
  ///
  /// ١٥ ديسمبر ٢٠٢٦: كان `HH:mm` بنظام ٢٤ ساعة، فالصف الواحد كان بيخلط
  /// ١:٠٤ مع ١٣:٣٨. القاعدة: ١٢ ساعة بـص/م في كل الخانات.
  static String clock(DateTime at) => widgetLabel(at);
}

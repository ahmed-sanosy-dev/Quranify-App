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
    );
  }

  /// الحمولة اللي بتتبعت للـnative (المفاتيح مشتركة مع Kotlin).
  Map<String, Object> toMap() => <String, Object>{
        'hijri': hijri,
        'day': day,
        'next_name': next.arabic,
        'next_at': nextAt.millisecondsSinceEpoch,
        // النص الجاهز ١٢ ساعة بـص/م بأرقام عربية-هندية: الودجت بيرسمه زي ما
        // هو، فمصدر الصيغة واحد (Dart) ومفيش صيغتين بيتخالفوا.
        'next_label': PrayerCalculator.label(nextAt),
        for (final name in PrayerName.values)
          'time_${name.name}': times[name]?.millisecondsSinceEpoch ?? 0,
        for (final name in PrayerName.values)
          'time_${name.name}_label': times[name] == null
              ? ''
              : PrayerCalculator.label(times[name]!),
        'time_sunrise': sunrise?.millisecondsSinceEpoch ?? 0,
        'time_sunrise_label':
            sunrise == null ? '' : PrayerCalculator.label(sunrise!),
      };

  /// الوقت بصيغة ١٢ ساعة بـص/م بأرقام عربية-هندية: «٥:٠٣ ص».
  ///
  /// ١٥ ديسمبر ٢٠٢٦: كان `HH:mm` بنظام ٢٤ ساعة، فالصف الواحد كان بيخلط
  /// ١:٠٤ مع ١٣:٣٨. القاعدة: ١٢ ساعة بـص/م في كل الخانات.
  static String clock(DateTime at) => PrayerCalculator.label(at);
}

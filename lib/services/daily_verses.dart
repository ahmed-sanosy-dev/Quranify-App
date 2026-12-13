// آية اليوم: جدول ثابت من (سورة:آية) محفوظ في الكود، والنص بيتقرا من حزمة
// `quran` (رخصة MIT، وهي أصلًا في `pubspec.yaml`).
//
// ليه كده: نفس الآية لكل الناس في نفس اليوم، وبتتغيّر كل يوم، وبلا إنترنت،
// ومفيش جدول ٣٦٦ صف يدوي ولا مصحف كامل في الكود الأصلي.
//
// الاختيار: رقم اليوم في السنة (١..٣٦٦) ناقص واحد، باقي القسمة على عدد
// الآيات في الجدول. مفيش عشوائية ومفيش تاريخ محفوظ في الملفات، ففتح التطبيق
// مرتين في نفس اليوم يعطي نفس الآية، واليوم اللي بعده آية تانية.
//
// كل (سورة:آية) هنا متحقَّق منها في `test/daily_verses_test.dart`: الآية موجودة
// فعلًا في الحزمة، ومفيش تكرار، وطول نصها مناسب لسطر الودجت.
//
// نفس الجدول متولّد في الـnative في
// `android/app/src/main/kotlin/com/tarteel/app/DailyVerseNative.kt` عشان الودجت
// يحسب آية اليوم بنفسه لو Dart ما اشتغلش. الملف ده هو المصدر الوحيد: عدّل هنا
// وبعدين شغّل `dart run tool/sync_daily_verses.dart`، و
// `test/daily_verses_sync_test.dart` بيفشل لو نسيت.
class DailyVerses {
  const DailyVerses._();

  /// آيات قصيرة (أقل من ٩٦ حرفًا) من سور مختلفة.
  static const List<({int surah, int ayah})> table = <({int surah, int ayah})>[
    (surah: 1, ayah: 1),
    (surah: 2, ayah: 152),
    (surah: 3, ayah: 139),
    (surah: 94, ayah: 5),
    (surah: 15, ayah: 49),
    (surah: 51, ayah: 56),
    (surah: 93, ayah: 5),
    (surah: 36, ayah: 82),
    (surah: 2, ayah: 45),
    (surah: 87, ayah: 14),
    (surah: 55, ayah: 13),
    (surah: 20, ayah: 25),
    (surah: 33, ayah: 41),
    (surah: 53, ayah: 39),
    (surah: 94, ayah: 6),
    (surah: 84, ayah: 6),
    (surah: 16, ayah: 128),
    (surah: 26, ayah: 80),
    (surah: 71, ayah: 10),
    (surah: 1, ayah: 5),
    (surah: 89, ayah: 27),
    (surah: 54, ayah: 17),
    (surah: 92, ayah: 5),
    (surah: 23, ayah: 1),
    (surah: 42, ayah: 43),
    (surah: 79, ayah: 40),
    (surah: 95, ayah: 4),
    (surah: 21, ayah: 83),
    (surah: 91, ayah: 9),
    (surah: 68, ayah: 4),
    (surah: 14, ayah: 40),
    (surah: 76, ayah: 8),
    (surah: 99, ayah: 7),
    (surah: 72, ayah: 18),
    (surah: 80, ayah: 34),
    (surah: 93, ayah: 11),
    (surah: 98, ayah: 7),
    (surah: 74, ayah: 3),
    (surah: 81, ayah: 29),
    (surah: 108, ayah: 1),
    (surah: 90, ayah: 17),
    (surah: 70, ayah: 5),
    (surah: 107, ayah: 4),
    (surah: 73, ayah: 8),
    (surah: 105, ayah: 1),
    (surah: 96, ayah: 1),
    (surah: 82, ayah: 19),
    (surah: 106, ayah: 3),
    (surah: 97, ayah: 3),
    (surah: 109, ayah: 1),
    (surah: 112, ayah: 1),
    (surah: 113, ayah: 1),
    (surah: 114, ayah: 1),
    (surah: 104, ayah: 3),
    (surah: 110, ayah: 1),
  ];

  /// رقم اليوم في السنة: ١ يناير = ١، ٣١ ديسمبر = ٣٦٥ (أو ٣٦٦ في السنة الكبيسة).
  ///
  /// بنستخدم تاريخ UTC عشان التوقيت الصيفي ما يخلّيش الفرق كسور يوم.
  static int dayOfYear(DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day);
    return day.difference(DateTime.utc(date.year)).inDays + 1;
  }

  /// الآية المختارة لتاريخ معيّن.
  static ({int surah, int ayah}) pickForDate(DateTime date) =>
      table[(dayOfYear(date) - 1) % table.length];
}

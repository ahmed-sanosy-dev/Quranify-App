import '../helper/arabic_numbers.dart';
import 'khatma_plan.dart';
import 'khatma_run.dart';

/// ورد اليوم: رقم واحد وكلام واحد، من مكان واحد.
///
/// ١٧ ديسمبر ٢٠٢٦: الفريم فيه سطر «ورد اليوم ٧ صفحات · الكهف» تحت التحية،
/// وشاشة السور فيها أصلًا «ورد النهاردة: ٧ صفحة · ٢٣٪». لو كل سطح حسب
/// الورد بنفسه، بيحصل اللي بيحصل دايمًا في التطبيق ده: رقمين مختلفين عن
/// نفس الحاجة. فالحساب هنا مرة واحدة، والاتنين بيقرأوا منه.
///
/// **مفيش خطة = مفيش قيمة.** `of` بترجع `null`، والسطح بيسيب السطر خالص —
/// مش بيكتب «٠ صفحة» ولا صفر.
class KhatmaWird {
  const KhatmaWird({
    required this.pages,
    required this.percent,
    this.surahName,
    this.firstPage = 0,
    this.remainingPages = 0,
    this.daysLeft = 0,
  });

  /// ورد النهاردة بالصفحات (`KhatmaRun.todayTarget`).
  final int pages;

  /// نسبة الختمة اللي اتقريت (`KhatmaRun.fraction` × ١٠٠).
  final int percent;

  /// اسم السورة اللي الورد بيبدأ منها، لو معروف.
  final String? surahName;

  /// أول صفحة في ورد النهاردة (`KhatmaRun.nextUnreadPage`).
  final int firstPage;

  /// الصفحات الباقية في الختمة.
  final int remainingPages;

  /// الأيام الباقية بما فيها النهاردة.
  final int daysLeft;

  /// السطر زي ما الفريم كتبه: «ورد اليوم ٧ صفحات · الكهف».
  String get line {
    final String pagesPart =
        'ورد اليوم ${arabicDigits(pages)} ${pages == 1 ? 'صفحة' : 'صفحات'}';
    final String? surah = surahName;
    return surah == null ? pagesPart : '$pagesPart · $surah';
  }

  /// سطر بطاقة «الختمة» في شاشة السور — **نصّه مقفول زي ما كان**، واللي
  /// جاي من هنا هو الرقم بس. الاختبار بيثبّت الجملة بالحرف، فأي حد يغيّر
  /// كلام سطح موجود بيفشل قبل ما يوصل.
  String get surahsCardLine => 'ورد النهاردة: ${arabicDigits(pages)} صفحة · '
      '${arabicDigits(percent)}٪';

  /// سطر البطاقة: «من صفحة ٣٤١ · ٧ صفحات النهاردة».
  String get cardPages =>
      'من صفحة ${arabicDigits(firstPage)} · ${arabicDigits(pages)} صفحات النهاردة';

  /// سطر البطاقة التاني: «متبقي ٢١٠ صفحة · ٨ أيام».
  String get cardRemaining =>
      'متبقي ${arabicDigits(remainingPages)} صفحة · ${arabicDays(daysLeft)}';

  /// جمع الأيام بالعربي: ١ يوم · ٢ يومان · ٣–١٠ أيام · ١١+ يومًا.
  static String arabicDays(int days) {
    if (days == 1) return 'يوم واحد';
    if (days == 2) return 'يومان';
    final String n = arabicDigits(days);
    return days <= 10 ? '$n أيام' : '$n يومًا';
  }

  /// من خطة شغالة. `run == null` معناها مفيش خطة — والنتيجة `null`.
  static KhatmaWird? of(
    KhatmaRun? run,
    DateTime now, {
    String? surahName,
  }) {
    if (run == null) return null;
    final int pages = run.todayTarget(now);
    if (pages <= 0) return null;
    return KhatmaWird(
      pages: pages,
      percent: (run.fraction * 100).round(),
      surahName: surahName,
      firstPage: run.nextUnreadPage,
      remainingPages: run.remainingPages,
      daysLeft: run.daysLeft(now),
    );
  }

  /// نفس القيمة، واسم السورة بيتجاب من فهرس الصفحات ورقم السورة.
  static KhatmaWird? forRun({
    required KhatmaRun? run,
    required DateTime now,
    required KhatmaDivisions? divisions,
    required String Function(int surah)? surahTitle,
  }) {
    if (run == null) return null;
    String? name;
    final int page = run.nextUnreadPage;
    if (divisions != null && surahTitle != null && page >= 1) {
      name = surahTitle(divisions.surahOfPage(page));
    }
    return of(run, now, surahName: name);
  }
}

/// مفاتيح نصوص شاشات «B» — ملف خاص بالوكيل، مش `.arb`.
///
/// ليه ملف منفصل: قاعدة الفصل بتمنع تعديل ملفات الترجمة الموجودة
/// (`lib/l10n/app_ar.arb` و`app_en.arb`). القايمة كاملة في تقرير التسليم،
/// والباني بينقلها لـ`.arb` ويولّد `AppLocalizations`، وبعدها الشاشات تقرا
/// `l10n.sb…` بدل `SbStrings` ويتمسح الملف ده.
///
/// **النصوص منقولة حرفيًا من الفريمات** (`design/frames/gen_*.py`) — نفس
/// العنوان والسطر الفرعي ونص الحالة وزر الإجراء. الفريم بيقول الشكل والنص،
/// والقواعد بتقول الصح. أي تعديل في الصياغة بيحصل هنا في مكان واحد.
///
/// قاعدتان متطبّقتان:
/// * **مفيش رقم لاتيني في أي نص مبني** — كل عدد بيمر على `arabicDigits`.
/// * **الوحدة ملتصقة برقمها** — «٤ محطات» جملة واحدة، مش «٤» و«محطات» في
///   مكانين على الشاشة.
library;

import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/helper/bidi.dart';

class SbStrings {
  const SbStrings._();

  // ——— عام ———
  static const String retry = 'حاول مرة أخرى';
  static const String loading = 'بنجهّز المحتوى…';
  static const String searchClear = 'امسح البحث';
  static const String back = 'رجوع';

  // ——— الإذاعة ———
  static const String radioTitle = 'الإذاعة';
  static const String radioSearchHint = 'ابحث عن قارئ';
  static const String radioLive = 'بث مباشر';
  static const String radioLoadingSubtitle = 'جارٍ الاتصال بالمحطات…';
  static const String radioEmptySubtitle = 'لا توجد محطات';
  static const String radioEmptyTitle = 'قائمة المحطات فارغة';
  static const String radioEmptyHint =
      'تُحدَّث المحطات مع المحتوى. تحقّق من الاتصال ثم أعد فتح الشاشة.';
  static const String radioErrorSubtitle = 'تعذّر تشغيل البث';
  static const String radioErrorTitle = 'لم نتمكّن من الاتصال';
  static const String radioErrorHint =
      'قد يكون البث متوقفًا أو الشبكة غير متاحة. جرّب محطة أخرى أو أعد المحاولة.';
  static const String radioOtherStation = 'محطة أخرى';
  static const String radioPlay = 'تشغيل المحطة';
  static const String radioPlaying = 'شغّالة دلوقتي';
  static const String radioUnavailable =
      'الإذاعة مش متاحة دلوقتي، جرّب إذاعة تانية';

  // ——— الفيديو ———
  static const String videosTitle = 'الفيديو';
  static const String videosSearchHint = 'ابحث عن سورة';
  static const String videosLoadingSubtitle = 'جارٍ تحميل المقاطع…';
  static const String videosEmptySubtitle = 'لا توجد مقاطع';
  static const String videosEmptyTitle = 'لم تُضف مقاطع بعد';
  static const String videosEmptyHint =
      'تُضاف المقاطع مع المحتوى. يمكنك متابعة التلاوة الصوتية من المصحف.';
  static const String videosEmptyAction = 'افتح المصحف';
  static const String videosErrorSubtitle = 'تعذّر تشغيل المقطع';
  static const String videosErrorTitle = 'لم نتمكّن من تشغيل الفيديو';
  static const String videosErrorHint =
      'قد يكون المقطع غير منزّل أو الشبكة غير متاحة. أعد المحاولة.';
  static const String videosDownload = 'تنزيل المقطع';
  static const String videoOpen = 'افتح التلاوة';

  // ——— عن التطبيق ———
  static const String aboutTitle = 'عن التطبيق';
  static const String aboutAppName = 'ترتيل';
  static const String aboutDescription =
      'مصحف ومواقيت وأذكار في تطبيق واحد. يعمل بلا إنترنت بعد التنزيل.';
  static const String aboutVersionPrefix = 'الإصدار';
  static const String aboutLicenses = 'التراخيص';
  static const String aboutFonts = 'الخطوط';
  static const String aboutPrivacy = 'سياسة الخصوصية';
  static const String aboutContact = 'تواصل معنا';
  static const String aboutLoadingSubtitle = 'جارٍ قراءة بيانات الإصدار…';
  static const String aboutEmptyTitle = 'لا توجد بيانات إضافية';
  static const String aboutEmptyHint =
      'بيانات التراخيص والخطوط تُقرأ من التطبيق نفسه، ولم تُعدّ بعد.';
  static const String aboutEmptyAction = 'إعادة القراءة';
  static const String aboutErrorSubtitle = 'تعذّر قراءة بيانات الإصدار';
  static const String aboutErrorTitle = 'لم نتمكّن من قراءة المعلومات';
  static const String aboutErrorHint =
      'الإصدار ظاهر بالأعلى، لكن ملفات التراخيص لم تُقرأ. أعد المحاولة.';
  static const String aboutOpenLink = 'افتح الرابط';

  // ——— التسبيح ———
  static const String tasbihTitle = 'التسبيح';
  static const String tasbihLoadingSubtitle = 'جارٍ تجهيز عدّاد التسبيح…';
  static const String tasbihEmptySubtitle = 'لم تبدأ وردًا بعد';
  static const String tasbihEmptyTitle = 'ابدأ عدّاد التسبيح';
  static const String tasbihEmptyHint =
      'اختر ذكرًا من القائمة أو اكتب ذكرك، واضبط الهدف. '
      'يُحفظ العدّاد تلقائيًا عند مغادرة الشاشة.';
  static const String tasbihEmptyAction = 'ابدأ التسبيح';
  static const String tasbihErrorSubtitle = 'تعذّر حفظ العدّاد';
  static const String tasbihErrorTitle = 'لم نتمكّن من حفظ آخر ورد';
  static const String tasbihErrorHint =
      'العدّاد يعمل، لكن الحفظ المحلي فشل. لن تفقد عدّك الحالي، '
      'وسنعيد المحاولة عند مغادرة الشاشة.';
  static const String tasbihContinueWithoutSave = 'تابع بلا حفظ';
  static const String tasbihReset = 'تصفير';
  static const String tasbihSave = 'حفظ الورد';
  static const String tasbihOf = 'من';
  static const String tasbihTap = 'سبّح';

  // ——— الأسماء ———
  static const String asmaTitle = 'الأسماء الحسنى';
  static const String asmaSearchHint = 'ابحث في الأسماء';
  static const String asmaLoadingSubtitle = 'جارٍ تحميل الأسماء…';
  static const String asmaEmptySubtitle = 'لا نتائج';
  static const String asmaEmptyTitle = 'لا اسم مطابق';
  static const String asmaEmptyHint = 'جرّب كلمة أقصر أو امسح البحث لعرض الأسماء كلها.';
  static const String asmaEmptyAction = 'امسح البحث';
  static const String asmaErrorSubtitle = 'تعذّر تحميل الأسماء';
  static const String asmaErrorTitle = 'لم نتمكّن من قراءة الأسماء';
  static const String asmaErrorHint =
      'الأسماء جزء من المحتوى المحلي. أعد فتح الشاشة أو حاول مرة أخرى.';
  static const String asmaClose = 'قفل';
  static const String asmaMeaning = 'المعنى';

  // ——— الأحاديث ———
  static const String hadithTitle = 'الأحاديث';
  static const String hadithSearchHint = 'ابحث في نص الحديث';
  static const String hadithLoadingSubtitle = 'جارٍ تحميل الأحاديث…';
  static const String hadithEmptySubtitle = 'لا توجد أحاديث في هذا الباب';
  static const String hadithEmptyTitle = 'هذا الباب فارغ';
  static const String hadithEmptyHint =
      'تُحدَّث الأبواب مع المحتوى. جرّب بابًا آخر أو عُد لاحقًا.';
  static const String hadithEmptyAction = 'الأبواب الأخرى';
  static const String hadithErrorSubtitle = 'تعذّر تحميل الأحاديث';
  static const String hadithErrorTitle = 'لم نتمكّن من قراءة النص';
  static const String hadithErrorHint =
      'تحتاج الأحاديث إلى تنزيل في المرة الأولى. '
      'تحقّق من الاتصال ثم حاول مرة أخرى.';
  static const String hadithErrorSecondary = 'المحفوظ على الجهاز';
  static const String hadithCopy = 'نسخ';
  static const String hadithCopied = 'اتنسخ';

  // ——— القشرة ———
  static const String homeTitle = 'ترتيل';
  static const String homeGreeting = 'السلام عليكم';
  static const String homeSearchHint = 'ابحث عن سورة أو قارئ';
  static const String homeRecent = 'آخر ما شغّلت';
  static const String homeFavorites = 'المفضلة';
  static const String homeVerseOfDay = 'آية اليوم';
  static const String khatmaTitle = 'الختمة';
  static const String homeLoadingSubtitle = 'جارٍ تجهيز صفحتك…';
  static const String homeEmptyTitle = 'لم تشغّل سورة بعد';
  static const String homeEmptyHint =
      'ستظهر هنا آخر سورة سمعتها، وتظهر المفضلة بعد إضافتها.';
  static const String homeEmptyAction = 'افتح المصحف';
  static const String homeErrorTitle = 'تعذّر تحميل آخر ما شغّلت';
  static const String homeErrorHint =
      'السجل محفوظ على الجهاز ولم يُقرأ. لن يُفقد، وسنعيد المحاولة.';
  static const String homePlay = 'شغّل السورة';
  static const String homeOpenSurah = 'افتح السورة';

  // ——— صيغ فيها أرقام: الوحدة ملتصقة برقمها ———
  static String stationsLabel(int count) {
    final String word = count == 1
        ? 'محطة واحدة'
        : count == 2
            ? 'محطتان'
            : '${arabicDigits(count)} محطات';
    return '$word · $radioLive';
  }

  static String videosLabel(int count) {
    final String word = count == 1
        ? 'مقطع واحد'
        : count == 2
            ? 'مقطعان'
            : '${arabicDigits(count)} مقاطع';
    return '$word · تلاوات كاملة';
  }

  static String asmaLabel(int found, int total) =>
      '${arabicDigits(found)} اسمًا · من ${arabicDigits(total)}';

  static String hadithLabel(int count, String topics) {
    final String word = count == 1
        ? 'حديث واحد'
        : count == 2
            ? 'حديثان'
            : '${arabicDigits(count)} أحاديث';
    return topics.isEmpty ? word : '$word · $topics';
  }

  /// رقم الحديث داخل مجموعته: «حديث ٥».
  static String hadithNumber(int number) => 'حديث ${arabicDigits(number)}';

  /// «الدورات: ٣» — كان في الشاشة القديمة واتشال مع الخرز.
  static String tasbihCycles(int cycles) => 'الدورات: ${arabicDigits(cycles)}';

  /// «إغلاق البث» — كان في الشاشة القديمة، وبدونه مفيش طريقة توقف البث.
  static const String radioStop = 'إغلاق البث';
  static const String videosStop = 'إيقاف التشغيل';
  static const String hadithSource = 'المصدر';
  static const String hadithSourceTitle = 'مصدر الأحاديث';
  static const String ok = 'تمام';
  static const String hadithAllTopics = 'الكل';
  static const String aboutSupport = 'دعم التطوير';
  /// معرّف لاتيني جوه جملة عربية بيتعزل بـ`isolateLatin`. **من غير «@»:**
  /// `isolateLatin` بيلفّ الحروف اللاتينية بس، فالـ«@» كان بيفضل برّه
  /// وبيتحرك لآخر السطر (اتشاف في صورة ٢×: «adsy_dev@»).
  static final String aboutSupportDevValue =
      'إنستجرام · ${isolateLatin('adsy_dev')}';
  static final String aboutSupportPersonalValue =
      'إنستجرام · ${isolateLatin('ahmed_al_sanosy')}';
  static const String aboutArchiveValue = 'قناة عبد الكبير الحديدي · أرشيف الإنترنت';
  static const String aboutSupportPersonal = 'دعم شخصي';
  static const String aboutArchive = 'أرشيف التلاوات المرئية';
  static const String aboutLicencesTitle = 'التراخيص والإسناد';
  static const String aboutLibLicences = 'تراخيص المكتبات مفتوحة المصدر';
  static const String aboutLicencesSubtitle = 'مصادر البيانات وشروط ترخيصها';
  static const String aboutLegalese = '© ٢٠٢٦ ترتيل · MIT';
  static const String aboutLinkFailed = 'مش قادر أفتح الرابط دلوقتي';

  static const String hadithSourceNote =
      'الملف مخزّن مع التطبيق، فالقسم يعمل بدون إنترنت.';
  /// سطر المصدر في الكارت: الاسم بس. **الترخيص بيتعرض في نافذة «المصدر»
  /// وفي صفحة التراخيص** — نسخة الترخيص زي «1.0» رقم لاتيني، وقاعدة
  /// التطبيق إن كل رقم المستخدم بيقراه عربي-هندي، فمينفعش يتحوّل هنا.
  static String hadithSourceOnly(String source) => 'المصدر: $source';

  static String hadithSourceLine(String source, String licence) =>
      'المصدر: $source — $licence';

  static String asmaNumber(int number) =>
      'الاسم رقم ${arabicDigits(number)} من ${arabicDigits(99)}';

  /// رقم بأرقام عربية هندية — الطريق الوحيد لعرض أي عدد.
  static String number(Object value) => arabicDigits(value);

  /// «من ٣٣» تحت العدّاد: الهدف مرة واحدة في مكانه.
  static String ofTarget(int target) => '$tasbihOf ${arabicDigits(target)}';

  /// موضع التلاوة: «٢:١٤ من ١٢:٠٥».
  static String playbackPosition(Duration position, Duration total) =>
      '${_clock(position)} من ${_clock(total)}';

  /// الساعة بصيغة د:ثث بأرقام عربية هندية (العدد مش وقت ساعة، فبلا لاحقة ص/م).
  static String _clock(Duration value) {
    final int minutes = value.inMinutes;
    final int seconds = value.inSeconds % 60;
    return '${arabicDigits(minutes)}:'
        '${arabicDigits(seconds.toString().padLeft(2, '0'))}';
  }

  /// مدة مقطع: «٢٤:١٥» بأرقام عربية هندية وبخانات ثابتة.
  static String mediaLength(int seconds) {
    final int minutes = seconds ~/ 60;
    final int rest = seconds % 60;
    return '${arabicDigits(minutes)}:'
        '${arabicDigits(rest.toString().padLeft(2, '0'))}';
  }

  /// سطر الإسناد تحت آية اليوم: «الملك · الآية ١».
  static String verseCaption(String surahName, int ayah) =>
      '$surahName · الآية ${arabicDigits(ayah)}';
}

// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'ترتيل';

  @override
  String get tabListen => 'الإنصات';

  @override
  String get tabFavoritesNav => 'مفضلة';

  @override
  String get tabFavorites => 'المفضلة';

  @override
  String get tabSettings => 'الإعدادات';

  @override
  String get tabPrayerTimes => 'المواقيت';

  @override
  String get tabMushaf => 'المصحف';

  @override
  String get tabQibla => 'القبلة';

  @override
  String get searchHint => 'ابحث باسم السورة أو القارئ';

  @override
  String get allSurahs => 'كل السور';

  @override
  String get recentlyPlayed => 'آخر ما شغّلت';

  @override
  String get downloadsEmptyHint =>
      'افتح سورة من الرئيسية واضغط أيقونة التنزيل في المشغل، وهتلاقيها هنا تشتغل بلا إنترنت.';

  @override
  String get downloadSurah => 'تنزيل السورة';

  @override
  String downloadStarted(String surah) {
    return 'بدأ تنزيل «$surah»';
  }

  @override
  String get resumeTitle => 'كمّل من حيث وقفت';

  @override
  String get noSurahsPlayed => 'لم تشغّل سورة بعد';

  @override
  String get noFavoritesYet => 'لا مفضلة بعد';

  @override
  String get noFavoritesHint => 'أضف السور إلى المفضلة لتجدها هنا';

  @override
  String addedToPlaylist(String count) {
    return 'أُضيفت $count سورة إلى قائمة التشغيل';
  }

  @override
  String get surahAlreadyInPlaylist => 'السورة موجودة في قائمة التشغيل';

  @override
  String get deleteAll => 'حذف الكل';

  @override
  String get sleepTimer => 'مؤقّت النوم';

  @override
  String get cancel => 'إلغاء';

  @override
  String get ok => 'حسنًا';

  @override
  String get darkMode => 'الوضع الليلي';

  @override
  String get defaultReciter => 'القارئ الافتراضي';

  @override
  String get shareApp => 'شارك التطبيق';

  @override
  String get thanksForSharing => 'شكرًا لمشاركتك التطبيق';

  @override
  String get shareMessage =>
      'تطبيق ترتيل: استماع هادئ للقرآن الكريم مع أصوات الطبيعة.';

  @override
  String get aboutApp => 'عن التطبيق';

  @override
  String get aboutIntro =>
      'ترتيل تطبيق استماع للقرآن الكريم، مبني على مشروع Quranify مفتوح المصدر.';

  @override
  String get aboutLicenseTitle => 'رخصة MIT';

  @override
  String get aboutLicenseBody =>
      'MIT License\n\nCopyright (c) 2025 Alperen Aksoy\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

  @override
  String get aboutClose => 'إغلاق';

  @override
  String get searchSurah => 'ابحث عن سورة';

  @override
  String get toggleView => 'تبديل العرض بين قائمة وشبكة';

  @override
  String get closeSearch => 'إغلاق البحث';

  @override
  String get favoriteAdd => 'أضف إلى المفضلة';

  @override
  String get favoriteRemove => 'أزل من المفضلة';

  @override
  String get aboutQuranSourceTitle => 'مصدر نص القرآن';

  @override
  String get aboutQuranSourceBody =>
      'نص القرآن الكريم من مشروع تنزيل (tanzil.net)، ويُستخدم كما هو دون أي تعديل.';

  @override
  String get aboutSupportTitle => 'تواصل ودعم';

  @override
  String get aboutSupportDev => 'إنستجرام: ADSY DEV';

  @override
  String get aboutSupportPersonal => 'إنستجرام: Ahmed_AL_Sanosy';

  @override
  String get aboutLinkFailed => 'تعذّر فتح الرابط.';

  @override
  String get surfaceEmptyFavoritesTitle => 'لا توجد سور في المفضلة';

  @override
  String get surfaceEmptyFavoritesLine => 'اسحب السورة يمينًا ثم اختر «مفضلة»';

  @override
  String get surfaceLoadingTitle => 'جار التحميل';

  @override
  String get surfaceErrorTitle => 'تعذّر تجهيز قائمة السور';

  @override
  String get surfaceErrorBody =>
      'لم نستطع قراءة فهرس السور المضمَّن في التطبيق.';

  @override
  String get surfaceErrorRetry => 'إعادة المحاولة';

  @override
  String get tourCardTitle => 'ثلاث إيماءات على هذه الشاشة';

  @override
  String get tourCardSubtitle => 'كل ما تحتاجه لبدء المراجعة';

  @override
  String get tourRow1Title => 'اضغط على السورة';

  @override
  String get tourRow1Sub => 'افتح من حيث توقفت';

  @override
  String get tourRow2Title => 'اسحب السورة يمينًا';

  @override
  String get tourRow2Sub => 'أضفها إلى قائمة التشغيل';

  @override
  String get tourRow3Title => 'اضغط مطولًا';

  @override
  String get tourRow3Sub => 'اختر عدة سور لإضافتها للمفضلة أو القائمة';

  @override
  String get tourCardDone => 'فهمت';

  @override
  String get tourListen => 'اضغط للاستماع إلى السورة';

  @override
  String get tourSwipe => 'اسحب لأعلى لمزيد من الخيارات';

  @override
  String get tourHold => 'اضغط مطولًا لاختيار أكثر من سورة';

  @override
  String get tourSearch => 'ابحث عن سورة';

  @override
  String get tourLayout => 'غيّر طريقة العرض';

  @override
  String get natureSoundConsentTitle => 'صوت الطبيعة';

  @override
  String get natureSoundConsentBody =>
      'صوت الطبيعة بيشتغل مع التلاوة في نفس الوقت، وتقدر توقفه أو تظبط مستواه من أيقونة الصوت في المشغّل.';

  @override
  String get natureSoundConsentAllow => 'موافق';

  @override
  String get natureSoundConsentDeny => 'مش دلوقتي';

  @override
  String get recitationVolume => 'مستوى التلاوة';

  @override
  String get natureVolume => 'مستوى صوت الطبيعة';

  @override
  String get soundOff => 'بدون صوت طبيعة';

  @override
  String get soundRain => 'مطر';

  @override
  String get soundBeach => 'مواج';

  @override
  String get errorNetwork => 'مفيش اتصال بالإنترنت. اتأكد من الشبكة وجرب تاني.';

  @override
  String get errorNotFound => 'التلاوة دي مش متاحة دلوقتي. جرب قارئ تاني.';

  @override
  String get errorServer => 'السيرفر مش متاح دلوقتي. جرب بعد شوية.';

  @override
  String get errorUnknown => 'حصلت مشكلة غير متوقعة. جرب تاني.';

  @override
  String get retry => 'جرّب تاني';

  @override
  String get statusLoading => 'جارٍ التحميل…';

  @override
  String get statusPlaying => 'شغّال';

  @override
  String get statusPaused => 'متوقف';

  @override
  String get listShapeLabel => 'شكل قائمة السور';

  @override
  String get playerShapeLabel => 'شكل المشغّل';

  @override
  String get shapeCurrent => 'الشكل الحالي';

  @override
  String get shapeListCurrent => 'بطاقات بنجمة';

  @override
  String get shapePlayerCurrent => 'غلاف وأزرار';

  @override
  String get shapeCards => 'بطاقات هادئة';

  @override
  String get shapeFlat => 'قائمة مسطّرة';

  @override
  String get shapeGrid => 'شبكة مصغّرة';

  @override
  String get shapeFullCover => 'غلاف كامل';

  @override
  String get shapeFloating => 'بطاقة عائمة';

  @override
  String get shapeMinimal => 'بسيط مفتوح';

  @override
  String get downloads => 'التنزيلات';

  @override
  String get downloadsAndroidOnly =>
      'التنزيل متاح على أندرويد فقط. المتصفح لا يحفظ تلاوات للاستماع بدون إنترنت.';

  @override
  String get downloadsEmpty => 'لا تنزيلات بعد';

  @override
  String downloadsCount(int count, String n) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n سورة في القائمة',
      many: '$n سورة في القائمة',
      few: '$n سور في القائمة',
      two: 'سورتان في القائمة',
      one: 'سورة واحدة في القائمة',
      zero: 'لا سور في القائمة',
    );
    return '$_temp0';
  }

  @override
  String get downloadQueued => 'في الانتظار';

  @override
  String get downloadRunning => 'جارٍ التنزيل';

  @override
  String get downloadPaused => 'موقوف';

  @override
  String get downloadDone => 'تم التنزيل';

  @override
  String get downloadFailed => 'فشل التنزيل';

  @override
  String get downloadPause => 'إيقاف مؤقت';

  @override
  String get downloadResume => 'استئناف';

  @override
  String get downloadRetry => 'إعادة المحاولة';

  @override
  String get downloadCancel => 'إلغاء التنزيل';

  @override
  String get downloadDelete => 'حذف التنزيل';

  @override
  String get deleteAllDownloads => 'حذف كل التنزيلات';

  @override
  String downloadSurahTitle(String number) {
    return 'سورة رقم $number';
  }

  @override
  String downloadProgress(String done, String total) {
    return '$done من $total';
  }

  @override
  String get tasbih => 'السبحة';

  @override
  String tasbihCycles(String count) {
    return 'الدورات: $count';
  }

  @override
  String get tasbihReset => 'تصفير';

  @override
  String get tasbihResetAll => 'تصفير الكل';

  @override
  String get tasbihTargetNone => 'بلا حد';

  @override
  String get tasbihTapHint => 'اضغط للتسبيح';

  @override
  String get tasbihComplete => 'أكملت الهدف';

  @override
  String get reminder => 'تذكير الورد';

  @override
  String get reminderOff => 'مقفول';

  @override
  String get reminderTimeTitle => 'وقت تذكير الورد';

  @override
  String get aboutAzkarTitle => 'إسناد أذكار السبحة';

  @override
  String get aboutAzkarBody =>
      'نصوص أذكار السبحة مأخوذة من مشروع OpenDua. الإصدار 0.0.4 على opendua.org. بياناته التحريرية منشورة تحت رخصة CC BY 4.0. ولا يدّعي المشروع ملكية النصوص الدينية الأصلية.';

  @override
  String get reminderPermissionDenied =>
      'لم يُمنح إذن الإشعارات، فالتذكير باقٍ مقفولًا.';

  @override
  String get aboutAzkarSectionsTitle => 'إسناد الأذكار';

  @override
  String get aboutAzkarSectionsBody =>
      'نصوص الأذكار ونقلها اللاتيني وترجماتها من مشروع SAKINA DevGroup. منشورة تحت رخصة CC BY 4.0. وتُعرض كما هي بلا تعديل. عناوين الأقسام معرَّبة للدلالة، واسم القسم الأصلي يظهر تحتها. الرابط: github.com/SakinaDevGroup/dua-azkar-translation-transliteration';

  @override
  String get aboutRecitationsTitle => 'إسناد التلاوات';

  @override
  String get aboutRecitationsBody =>
      'ملفات التلاوة الصوتية من mp3quran.net: تُنزَّل مباشرة وقت الطلب وتُستخدم داخل التطبيق، ولا تُضمَّن فيه ولا يُعاد توزيعها ولا تُعدَّل. والموقع ينشر إتاحة مواده للجميع للاستخدام الشخصي والتجاري.';

  @override
  String get openSurahFailed => 'مش قادرين نفتح السورة. جرّب تاني.';
}

/// مصدر نص القرآن المعروض في التطبيق.
///
/// نص المصحف في شاشة المصحف مأخوذ من تنزيل (tanzil.net) تحت CC BY 3.0،
/// فالإسناد الذي يشترطه الترخيص يظهر في «عن التطبيق». النص نفسه لا يُعدَّل.
const bool kQuranTextFromTanzil = true;

/// رابط مشروع تنزيل كما يشترطه ترخيصه.
const String kTanzilUrl = 'https://tanzil.net';

/// صفحة رخصة النص الرسمية على تنزيل (CC BY 3.0).
const String kTanzilLicenseUrl = 'https://tanzil.net/docs/text_license';

/// سطر الإسناد الظاهر في «عن التطبيق» — صيغته كما يشترطها ترخيص CC BY 3.0.
const String kQuranAttributionLine = 'النص: تنزيل — tanzil.net';

/// إشعار الرخصة الظاهر تحت سطر الإسناد.
const String kQuranLicenseNotice =
    'نص القرآن الكريم مُستخدم بموجب رخصة Creative Commons Attribution 3.0 (CC BY 3.0). '
    'يُسمح بالنسخ والتوزيع والاستخدام مع نسبة النص إلى مشروع تنزيل، والنص نفسه غير معدَّل.';

/// بصمات ملفات النص كما نُزّلت — مسجّلة أيضًا في docs/asset-register.md.
const Map<String, String> kQuranTextFingerprints = <String, String>{
  'assets/quran/quran-uthmani.txt':
      'bf4f57b968d03f4131c070b1e285da9be0e0a108a21c910e872801ca273312c8',
  'assets/quran/quran-simple-clean.txt':
      '228df2a717671aeb9d2ff573002bd28d6b3f973f4bc7153554e3a81663d67610',
  'assets/quran/surah-metadata.json':
      '9340aecea98009951ec47fa8ffc9c4f5bbbb1bfc6ae31318cb2dda3c9c54411c',
};

/// مصدر ملف الأذكار (FR-28) ورابطه كما يشترط ترخيص CC BY 4.0.
const String kAzkarSourceUrl =
    'https://github.com/SakinaDevGroup/dua-azkar-translation-transliteration';

/// مصدر التلاوات (FR-25 وFR-33) وصفحة شروطه المنشورة.
const String kMp3QuranUrl = 'https://mp3quran.net';
const String kMp3QuranTermsUrl = 'https://www.mp3quran.net/privacy-en.html';

/// حسابات الدعم المعتمدة (روابط إنستجرام، بلا روابط متجر).
const String kSupportDevUrl = 'https://instagram.com/adsy_dev';
const String kSupportPersonalUrl = 'https://instagram.com/ahmed_al_sanosy';

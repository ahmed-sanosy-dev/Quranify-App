/// مصدر نص القرآن المعروض في التطبيق.
///
/// حتى تُدمج بيانات النص (مرحلة ٦) يقرأ التطبيق النص من حزمة `quran`،
/// ولا تُعرض إسنادات مصدر في «عن التطبيق». عند دمج نص تنزيل (tanzil.net)
/// يُضبط [kQuranTextFromTanzil] على true فتظهر فقرة الإسناد التي يشترطها
/// ترخيص تنزيل، دون أي تعديل على النص نفسه.
const bool kQuranTextFromTanzil = false;

/// رابط مشروع تنزيل كما يشترطه ترخيصه.
const String kTanzilUrl = 'https://tanzil.net';

/// حسابات الدعم المعتمدة (روابط إنستجرام، بلا روابط متجر).
const String kSupportDevUrl = 'https://instagram.com/adsy_dev';
const String kSupportPersonalUrl = 'https://instagram.com/ahmed_al_sanosy';

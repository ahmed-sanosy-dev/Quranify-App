/// مصدر نص القرآن المعروض في التطبيق.
///
/// التطبيق في هذه المرحلة لا يعرض نصًا قرآنيًا (استماع فقط)، فلا إسناد
/// مصدر في «عن التطبيق» بعد. عند دمج نص تنزيل (tanzil.net) في مرحلة النص
/// يُضبط [kQuranTextFromTanzil] على true فتظهر فقرة الإسناد التي يشترطها
/// ترخيص تنزيل، دون أي تعديل على النص نفسه.
const bool kQuranTextFromTanzil = false;

/// رابط مشروع تنزيل كما يشترطه ترخيصه.
const String kTanzilUrl = 'https://tanzil.net';

/// حسابات الدعم المعتمدة (روابط إنستجرام، بلا روابط متجر).
const String kSupportDevUrl = 'https://instagram.com/adsy_dev';
const String kSupportPersonalUrl = 'https://instagram.com/ahmed_al_sanosy';

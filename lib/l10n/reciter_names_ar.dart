/// خريطة أسماء القرّاء العربية.
///
/// الأسماء تأتي من `lib/consts/recitations.dart` بالحرف اللاتيني كما تعيدها
/// api.quran.com. القائمة هنا تغطي الأسماء المعروفة فقط، وأي اسم غير موجود
/// يظهر كما هو بلا تخمين أو ترجمة مُخترعة (قرار أحمد، 9 ديسمبر 2026).
const Map<String, String> reciterNamesAr = {
  'AbdulBaset AbdulSamad': 'عبد الباسط عبد الصمد',
  'Abdur-Rahman as-Sudais': 'عبد الرحمن السديس',
  'Abu Bakr al-Shatri': 'أبو بكر الشاطري',
  'Hani ar-Rifai': 'هاني الرفاعي',
  'Mahmoud Khalil Al-Husary': 'محمود خليل الحصري',
  'Mishari Rashid al-`Afasy': 'مشاري راشد العفاسي',
  'Mohamed Siddiq al-Minshawi': 'محمد صديق المنشاوي',
  'Sa`ud ash-Shuraym': 'سعود الشريم',
  'Mohamed al-Tablawi': 'محمد الطبلاوي',
  'Yasser Al-Dosari': 'ياسر الدوسري',
};

/// يرجع الاسم العربي إن كان معروفًا، وإلا الاسم الأصلي كما هو.
String reciterNameAr(String latinName) => reciterNamesAr[latinName] ?? latinName;

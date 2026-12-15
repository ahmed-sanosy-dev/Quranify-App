/// إسناد أصوات الأذان: التسجيلات الأربعة اللي في `res/raw` كلها بترخيص
/// مفتوح، وCC BY بتلزمنا نكتب الإسناد ده في التطبيق. النصوص تحت حرفية زي ما
/// كتبها صاحب التجميع، ومعاها رابط الرخصة.
class AdhanCredit {
  const AdhanCredit({
    required this.title,
    required this.body,
    required this.linkLabel,
    required this.url,
    this.resource,
    this.shortName,
    this.muezzin,
    this.creditLine,
  });

  /// مورد الصوت في `res/raw` (نفس `PrayerSound.resource`) — ده اللي بيربط
  /// الإسناد بصوت الأذان المختار، فمفيش نصين لنفس التسجيل في ملفين.
  final String? resource;

  /// الاسم القصير اللي بيتعرض في الإعدادات («أذان مكة»).
  final String? shortName;

  /// اسم المؤذن لو التسجيل بيسمّيه.
  final String? muezzin;

  /// سطر الإسناد القصير لشاشة المواقيت («تسجيل الحرم المكي»).
  final String? creditLine;

  final String title;
  final String body;
  final String linkLabel;
  final String url;
}

const List<AdhanCredit> kAdhanCredits = <AdhanCredit>[
  AdhanCredit(
    title: 'أذان المسجد الحرام، مكة المكرمة (CC BY 3.0)',
    body: '«Time of Adhan, Great Mosque of Mecca - Jan 6, 2018»، تسجيل '
        'M SOHAIL Ahmad، عن ويكيميديا كومنز. التعديلات: استخراج مسار '
        'الصوت، تخفيف الترددات المنخفضة وخفض المستوى، وتحويله إلى OGG أحادي.',
    linkLabel: 'creativecommons.org/licenses/by/3.0',
    url: 'https://creativecommons.org/licenses/by/3.0/',
    resource: 'adhan_makkah',
    shortName: 'أذان مكة',
    creditLine: 'تسجيل الحرم المكي',
  ),
  AdhanCredit(
    title: 'أذان المسجد النبوي، المدينة المنورة (CC BY 3.0)',
    body: '«Call to Prayer from the Prophet\'s Mosque»، تسجيل ejaz215 '
        '(Freesound #33937)، عن ويكيميديا كومنز. التعديلات: قص الصمت من '
        'البداية، خفض المستوى، وتحويل الصوت إلى OGG أحادي.',
    linkLabel: 'creativecommons.org/licenses/by/3.0',
    url: 'https://creativecommons.org/licenses/by/3.0/',
    resource: 'adhan_madinah',
    shortName: 'أذان المدينة',
    creditLine: 'تسجيل المسجد النبوي',
  ),
  AdhanCredit(
    title: 'أذان كلاسيكي (CC0 1.0)',
    body: '«Beautiful adhan»، تسجيل Adam-synagda، عن ويكيميديا كومنز. '
        'التعديلات: قص الصمت من البداية، خفض المستوى، وتحويل الصوت إلى OGG '
        'أحادي. ذكر المصدر اختياري في CC0.',
    linkLabel: 'creativecommons.org/publicdomain/zero/1.0',
    url: 'https://creativecommons.org/publicdomain/zero/1.0/',
    resource: 'adhan_classic',
    shortName: 'أذان كلاسيكي',
    creditLine: 'تسجيل أذان كلاسيكي',
  ),
  AdhanCredit(
    title: 'أذان فجر عيد الفطر، مسجد مالمو (CC BY 3.0)',
    body: '«Eid al-Fitr Fajr azan at Malmö Mosque - 19 August 2012»، تسجيل '
        'Islamic Center Malmö، المؤذن Besim Azemi، عن ويكيميديا كومنز. '
        'التعديلات: استخراج مسار الصوت، قص المقدمة وما بعد الأذان، خفض '
        'المستوى، وتحويله إلى OGG أحادي.',
    linkLabel: 'creativecommons.org/licenses/by/3.0',
    url: 'https://creativecommons.org/licenses/by/3.0/',
    resource: 'adhan_fajr',
    shortName: 'أذان الفجر',
    muezzin: 'Besim Azemi',
    creditLine: 'تسجيل مسجد مالمو',
  ),
];

/// إسناد الصوت المختار، أو null لو الصوت مش تسجيل أذان (نغمة تنبيه).
AdhanCredit? adhanCreditFor(String? resource) {
  if (resource == null) return null;
  for (final credit in kAdhanCredits) {
    if (credit.resource == resource) return credit;
  }
  return null;
}

/// الاسم اللي بيتعرض للمستخدم لصوت الأذان: الاسم القصير، ومعه اسم المؤذن لو
/// التسجيل بيسمّيه. مصدر واحد للاسم في الإعدادات وفي شاشة المواقيت.
String adhanSoundLabel({
  required String fallbackName,
  required String? resource,
}) {
  final credit = adhanCreditFor(resource);
  if (credit == null) return fallbackName;
  final name = credit.shortName ?? fallbackName;
  final muezzin = credit.muezzin;
  return muezzin == null ? name : '$name · $muezzin';
}

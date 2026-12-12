/// إسناد أصوات الأذان: التسجيلات الأربعة اللي في `res/raw` كلها بترخيص
/// مفتوح، وCC BY بتلزمنا نكتب الإسناد ده في التطبيق. النصوص تحت حرفية زي ما
/// كتبها صاحب التجميع، ومعاها رابط الرخصة.
class AdhanCredit {
  const AdhanCredit({
    required this.title,
    required this.body,
    required this.linkLabel,
    required this.url,
  });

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
  ),
  AdhanCredit(
    title: 'أذان المسجد النبوي، المدينة المنورة (CC BY 3.0)',
    body: '«Call to Prayer from the Prophet\'s Mosque»، تسجيل ejaz215 '
        '(Freesound #33937)، عن ويكيميديا كومنز. التعديلات: قص الصمت من '
        'البداية، خفض المستوى، وتحويل الصوت إلى OGG أحادي.',
    linkLabel: 'creativecommons.org/licenses/by/3.0',
    url: 'https://creativecommons.org/licenses/by/3.0/',
  ),
  AdhanCredit(
    title: 'أذان كلاسيكي (CC0 1.0)',
    body: '«Beautiful adhan»، تسجيل Adam-synagda، عن ويكيميديا كومنز. '
        'التعديلات: قص الصمت من البداية، خفض المستوى، وتحويل الصوت إلى OGG '
        'أحادي. ذكر المصدر اختياري في CC0.',
    linkLabel: 'creativecommons.org/publicdomain/zero/1.0',
    url: 'https://creativecommons.org/publicdomain/zero/1.0/',
  ),
  AdhanCredit(
    title: 'أذان فجر عيد الفطر، مسجد مالمو (CC BY 3.0)',
    body: '«Eid al-Fitr Fajr azan at Malmö Mosque - 19 August 2012»، تسجيل '
        'Islamic Center Malmö، المؤذن Besim Azemi، عن ويكيميديا كومنز. '
        'التعديلات: استخراج مسار الصوت، قص المقدمة وما بعد الأذان، خفض '
        'المستوى، وتحويله إلى OGG أحادي.',
    linkLabel: 'creativecommons.org/licenses/by/3.0',
    url: 'https://creativecommons.org/licenses/by/3.0/',
  ),
];

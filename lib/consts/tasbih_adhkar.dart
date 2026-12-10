// ignore_for_file: deprecated_member_use
/// أذكار السبحة (FR-29) بنصّها الحرفي ومصدرها.
///
/// المصدر: OpenDua v0.0.4 — https://opendua.org/downloads
/// الترخيص: «OpenDua's own editorial material and dataset structure are
/// published under CC BY 4.0. The underlying religious text is not claimed.»
/// https://opendua.org/licence/data
///
/// النص منقول حرفيًا بالتشكيل كما في ملف `v0.0.4/catalogue.json`، ومعه رقم
/// البند (`entry id`) الذي جاء منه، ولا يُعدَّل حرف ولا يُقتطع ذكر من ذكر أطول.
class TasbihDhikr {
  const TasbihDhikr({
    required this.text,
    required this.entryIds,
  });

  /// النص العربي المشكول حرفيًا من المصدر.
  final String text;

  /// بنود OpenDua التي ورد فيها النص.
  final List<String> entryIds;
}

/// الأذكار الأربعة التي يختار بينها المستخدم في السبحة.
const List<TasbihDhikr> kTasbihAdhkar = <TasbihDhikr>[
  TasbihDhikr(text: 'سُبْحَانَ اللَّهِ', entryIds: <String>['entry-000069']),
  TasbihDhikr(text: 'الْحَمْدُ لِلَّهِ', entryIds: <String>['entry-000106']),
  TasbihDhikr(text: 'اللَّهُ أَكْبَرُ', entryIds: <String>['entry-000106']),
  TasbihDhikr(
    text: 'لاَ إِلَهَ إِلاَّ اللَّهُ',
    entryIds: <String>['entry-000153', 'entry-000264'],
  ),
];

/// سطر الإسناد الذي يظهر في «عن التطبيق».
const String kOpenDuaUrl = 'https://opendua.org';
const String kOpenDuaAttribution =
    'نصوص أذكار السبحة من OpenDua v0.0.4 (opendua.org)، بياناتها التحريرية وهيكلها منشورة تحت CC BY 4.0، ولا تدّعي OpenDua ملكية النصوص الدينية الأصلية.';

/// نص الإسناد الإنجليزي كما تنشره OpenDua نفسها في صفحة المطوّرين، ويُعرض
/// حرفيًا في بلوك مطوي داخل «عن التطبيق».
const String kOpenDuaAttributionEnglish =
    'OpenDua dataset v0.0.4 (https://opendua.org), by Ihsan Labs at the Human '
    'Development Fund. Based on Hisn al-Muslim by Sa\'id ibn Ali ibn Wahf '
    'al-Qahtani. OpenDua editorial text, dataset structure and the recitation '
    'by Muhammad Jumah are licensed CC BY 4.0. OpenDua makes no ownership claim '
    'over the underlying religious texts.';

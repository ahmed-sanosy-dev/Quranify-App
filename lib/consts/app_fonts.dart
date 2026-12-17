// ١٧ ديسمبر ٢٠٢٦ — الخطوط المعلنة في التطبيق، بمصدر واحد.
//
// كان سطر «الخطوط» في شاشة «عن التطبيق» مكتوب بالإيد: «Cairo · Amiri ·
// Noto Kufi» — **تلات خطوط مش في التطبيق أصلًا**. واللي فيه فعلًا:
// IBMPlexSansArabic · ReemKufi · Amiri (من `FontManifest.json` جوه الـAPK).
//
// القايمة دي بقت المصدر، و`test/app_fonts_truth_test.dart` بيقارنها بـ
// `pubspec.yaml`: لو حد ضاف عيلة هناك ونساها هنا، الـCI يفشل. الفرق بين
// «صح دلوقتي» و«هيفضل صح» هو الاختبار ده.
//
// (فيه `Cairo` و`NotoKufiArabic` في `assets/fonts` لكنهم **مش معلنين** في
// pubspec بقصد — خطوط بديلة مش مستخدمة، فمش جزء من التطبيق ومش بيتقالوا.)

/// عيلة معلنة في `pubspec.yaml` + الاسم اللي بيتعرض للمستخدم.
typedef AppFont = ({String family, String display});

const List<AppFont> kAppFonts = <AppFont>[
  (family: 'IBMPlexSansArabic', display: 'IBM Plex Sans Arabic'),
  (family: 'ReemKufi', display: 'Reem Kufi'),
  (family: 'Amiri', display: 'Amiri'),
];

/// «IBM Plex Sans Arabic · Reem Kufi · Amiri» — بيتحسب، مش مكتوب.
String get appFontsLabel => kAppFonts.map((AppFont f) => f.display).join(' · ');

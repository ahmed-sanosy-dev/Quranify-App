import 'package:flutter/material.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// ثيم كامل يختاره المستخدم من الإعدادات.
///
/// قرار أحمد (١٥ ديسمبر ٢٠٢٦، رسالة 137970874): «يبني كله ويبني كله كثيمات
/// مختلفة المستخدم يختار منها». فالثيمات بقت بيانات، والاختيار بيتحفظ، والودجت
/// بياخد ألوان الثيم المختار كمان.
///
/// الثيم ما بيكسرش حاجة: كل شاشة بتقرا ألوانها من `Theme.of(context)`، فتبديل
/// الثيم بيغيّر الألوان والخطوط من غير ما يتلمس أي تخطيط.
class TarteelThemeSpec {
  const TarteelThemeSpec({
    required this.id,
    required this.nameAr,
    required this.brightness,
    required this.palette,
  });

  /// معرّف ثابت بيتحفظ في التفضيلات.
  ///
  /// المعرّف نص وليس ترتيبًا: ترتيب الثيمات ممكن يتغيّر، والاختيار المحفوظ
  /// لازم يفضل هو هو.
  final String id;

  /// الاسم اللي بيظهر للمستخدم.
  final String nameAr;

  final Brightness brightness;
  final TarteelPalette palette;

  bool get isDark => brightness == Brightness.dark;

  ThemeData get themeData =>
      buildTarteelTheme(palette: palette, brightness: brightness);
}

/// الثيمات الأربعة بقيم جدول التوكنز الرسمي (سبِك v6 §١٨).
///
/// كل هيكس هنا منقول بالحرف من الجدول: مفيش تقريب ولا إعادة اشتقاق. اللي مش
/// في الجدول مكتوب صريحًا كـTODO تحت، مش مخمّن في صمت.

/// ١ — «ليلة المحراب» (الافتراضي).
const TarteelThemeSpec kMihrabTheme = TarteelThemeSpec(
  id: 'mihrab_night',
  nameAr: 'ليلة المحراب',
  brightness: Brightness.dark,
  palette: TarteelPalette(
    background: Color(0xFF06120F),
    surface: Color(0xFF0C211B),
    raised: Color(0xFF123A31),
    text: Color(0xFFEDE6D8),
    secondaryText: Color(0xFF9BB0AA),
    mutedText: Color(0xFF809A92),
    accent: Color(0xFF2FD8A8),
    gold: Color(0xFFE3BE7E),
    danger: Color(0xFFE08A6B),
    onAccent: Color(0xFF04130F),
    // TODO(theme-tokens): ناقص من جدول v6 §١٨ لثيم «ليلة المحراب» اتنين
    // بس: `line` و`accent.deep`. القيمة اللي تحت مؤقتة (الخط = نفس المرتفع،
    // والتمييز الغامق = التمييز) لحد ما يوصلوا، وساعتها تُنقل بالحرف.
    line: Color(0xFF123A31),
    accentDeep: Color(0xFF2FD8A8),
  ),
);

/// ٢ — «ورق المصحف».
const TarteelThemeSpec kWaraqTheme = TarteelThemeSpec(
  id: 'parchment',
  nameAr: 'ورق المصحف',
  brightness: Brightness.light,
  palette: TarteelPalette(
    background: Color(0xFFF4EEE0),
    surface: Color(0xFFFFFCF4),
    raised: Color(0xFFEADFC8),
    line: Color(0xFFDCCFB4),
    text: Color(0xFF16211D),
    secondaryText: Color(0xFF4A5A52),
    mutedText: Color(0xFF58665E),
    accent: Color(0xFF0B6B52),
    accentDeep: Color(0xFF084F3D),
    gold: Color(0xFF845B0F),
    danger: Color(0xFFB23B2E),
    onAccent: Color(0xFFFFFFFF),
  ),
);

/// ٣ — «نيلي».
const TarteelThemeSpec kNiliTheme = TarteelThemeSpec(
  id: 'nile',
  nameAr: 'نيلي',
  brightness: Brightness.dark,
  palette: TarteelPalette(
    background: Color(0xFF071521),
    surface: Color(0xFF0D2130),
    raised: Color(0xFF123448),
    line: Color(0xFF1B3E52),
    text: Color(0xFFEDF3F8),
    secondaryText: Color(0xFF9FB4C2),
    mutedText: Color(0xFF889CA9),
    accent: Color(0xFF4E9FE0),
    accentDeep: Color(0xFF2F79B8),
    gold: Color(0xFFD9B26A),
    danger: Color(0xFFE4685F),
    onAccent: Color(0xFF04121C),
  ),
);

/// ٤ — «عبّاسي».
const TarteelThemeSpec kAbbasiTheme = TarteelThemeSpec(
  id: 'abbasid',
  nameAr: 'عبّاسي',
  brightness: Brightness.dark,
  palette: TarteelPalette(
    background: Color(0xFF150F16),
    surface: Color(0xFF221523),
    raised: Color(0xFF2E1C2E),
    line: Color(0xFF432C42),
    text: Color(0xFFF7F0F3),
    secondaryText: Color(0xFFB9A3AE),
    mutedText: Color(0xFF99848F),
    accent: Color(0xFFE38AA6),
    accentDeep: Color(0xFFC05F80),
    gold: Color(0xFFE9BE93),
    danger: Color(0xFFE4685F),
    onAccent: Color(0xFF1A0A11),
  ),
);

/// الثيم الليلي القديم (هوية «سكينة») — باقي لمن اختاره قبل كده.
const TarteelThemeSpec kNightTheme = TarteelThemeSpec(
  id: 'night',
  nameAr: 'ليلي',
  brightness: Brightness.dark,
  palette: TarteelTokens.dark,
);

/// الثيم النهاري القديم.
const TarteelThemeSpec kDayTheme = TarteelThemeSpec(
  id: 'day',
  nameAr: 'نهاري',
  brightness: Brightness.light,
  palette: TarteelTokens.light,
);

/// الثيمات الأربعة بتاعة التصميم، بالترتيب اللي بيظهر في الإعدادات.
const List<TarteelThemeSpec> kTarteelThemeSet = <TarteelThemeSpec>[
  kMihrabTheme,
  kWaraqTheme,
  kNiliTheme,
  kAbbasiTheme,
];

/// كل الثيمات المتاحة: الأربعة الأولى، وبعدها القديمين للتوافق.
const List<TarteelThemeSpec> kTarteelThemes = <TarteelThemeSpec>[
  kMihrabTheme,
  kWaraqTheme,
  kNiliTheme,
  kAbbasiTheme,
  kNightTheme,
  kDayTheme,
];

/// الثيم الافتراضي: «ليلة المحراب» (ثيم ١ في التصميم).
const TarteelThemeSpec kDefaultTarteelTheme = kMihrabTheme;

/// معرّفات قديمة اتغيّرت في v6 §١٨. الاختيار المحفوظ بمعرّف قديم بيتحوّل
/// للجديد بدل ما يرجع للافتراضي ويضيّع اختيار المستخدم.
const Map<String, String> kLegacyThemeIds = <String, String>{
  'mihrab': 'mihrab_night',
  'waraq': 'parchment',
  'nili': 'nile',
  'abbasi': 'abbasid',
};

/// يرجع الثيم بالمعرّف، ولو مش معروف يرجع الافتراضي بدل ما يرمي.
TarteelThemeSpec tarteelThemeById(String? id) {
  final resolved = kLegacyThemeIds[id] ?? id;
  for (final theme in kTarteelThemes) {
    if (theme.id == resolved) return theme;
  }
  return kDefaultTarteelTheme;
}

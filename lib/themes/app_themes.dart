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
  final String id;

  /// الاسم اللي بيظهر للمستخدم.
  final String nameAr;

  final Brightness brightness;
  final TarteelPalette palette;

  bool get isDark => brightness == Brightness.dark;

  ThemeData get themeData =>
      buildTarteelTheme(palette: palette, brightness: brightness);
}

/// مجموعة الثيمات الأربعة اللي سلّمها التصميم (سبِك v5، القسم ١٧)، ومعاها
/// الثيم اللي كان في التطبيق («ليلي») و«نهاري» كاحتياط للمستخدم القديم.
///
/// الألوان الأربعة الأساسية لكل ثيم (الخلفية/السطح/الأساسي/الذهبي) هي اللي
/// جت في التصميم بالحرف. النص والثانوي والتنبيه مش في التصميم، فمتاخدين من
/// نفس العائلة اللونية: نص فاتح على الثيمات الغامقة وغامق على الورقي.
///
/// الذهبي محجوز للصلاة الجاية والتاريخ الهجري بس، ومش لون تمييز عام.
// TODO(theme-tokens): القيم المشتقّة (`text`, `secondaryText`, `danger`) في
// الثيمات التلاتة ورق المصحف/نيلي/عبّاسي مؤقتة لحد ما جدول التوكنز الرسمي
// يوصل في سبِك v6 §17 (bg.deep, bg.surface, bg.raised, line, accent,
// accent.deep, gold, text.primary, text.secondary, text.muted, danger).
// لما يوصل: تُنقل القيم بالحرف من غير تعديل ولا تقريب ولا إعادة اشتقاق.

/// «ليلة المحراب» — الثيم الافتراضي.
const TarteelThemeSpec kMihrabTheme = TarteelThemeSpec(
  id: 'mihrab',
  nameAr: 'ليلة المحراب',
  brightness: Brightness.dark,
  palette: TarteelPalette(
    background: Color(0xFF06120F),
    surface: Color(0xFF0C211B),
    text: Color(0xFFEDE6D8),
    secondaryText: Color(0xFF9BB0AA),
    accent: Color(0xFF2FD8A8),
    danger: Color(0xFFE08A6B),
    gold: Color(0xFFE3BE7E),
  ),
);

/// «ورق المصحف» — الثيم الورقي الفاتح.
const TarteelThemeSpec kWaraqTheme = TarteelThemeSpec(
  id: 'waraq',
  nameAr: 'ورق المصحف',
  brightness: Brightness.light,
  palette: TarteelPalette(
    background: Color(0xFFF4EEE0),
    surface: Color(0xFFFFFCF4),
    text: Color(0xFF1B2A24),
    secondaryText: Color(0xFF5B6A62),
    accent: Color(0xFF0B6B52),
    danger: Color(0xFFA8452F),
    gold: Color(0xFF8E6210),
  ),
);

/// «نيلي».
const TarteelThemeSpec kNiliTheme = TarteelThemeSpec(
  id: 'nili',
  nameAr: 'نيلي',
  brightness: Brightness.dark,
  palette: TarteelPalette(
    background: Color(0xFF071521),
    surface: Color(0xFF0D2130),
    text: Color(0xFFE6EDF3),
    secondaryText: Color(0xFF93A7B8),
    accent: Color(0xFF4E9FE0),
    danger: Color(0xFFE08A6B),
    gold: Color(0xFFD9B26A),
  ),
);

/// «عبّاسي».
const TarteelThemeSpec kAbbasiTheme = TarteelThemeSpec(
  id: 'abbasi',
  nameAr: 'عبّاسي',
  brightness: Brightness.dark,
  palette: TarteelPalette(
    background: Color(0xFF150F16),
    surface: Color(0xFF221523),
    text: Color(0xFFF0E7EA),
    secondaryText: Color(0xFFB3A0AC),
    accent: Color(0xFFE38AA6),
    danger: Color(0xFFE08A6B),
    gold: Color(0xFFE9BE93),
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

/// يرجع الثيم بالمعرّف، ولو مش معروف يرجع الافتراضي بدل ما يرمي.
TarteelThemeSpec tarteelThemeById(String? id) {
  for (final theme in kTarteelThemes) {
    if (theme.id == id) return theme;
  }
  return kDefaultTarteelTheme;
}

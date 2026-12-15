import 'package:flutter/material.dart';

/// لوحة ألوان اتجاه واحد من هوية ترتيل.
class TarteelPalette {
  const TarteelPalette({
    required this.background,
    required this.surface,
    required this.text,
    required this.secondaryText,
    required this.accent,
    required this.danger,
    this.gold = const Color(0xFFE3BE7E),
  });

  /// لون خلفية الشاشات.
  final Color background;

  /// لون البطاقات والأسطح المرتفعة.
  final Color surface;

  /// لون النص الأساسي.
  final Color text;

  /// لون النص الثانوي والأوصاف.
  final Color secondaryText;

  /// لون التمييز والتفاعل.
  final Color accent;

  /// لون الذهبي: للصلاة الجاية والتاريخ الهجري بس (اتجاه «ليلة المحراب»).
  final Color gold;

  /// لون التنبيه والخطأ والإجراءات التدميرية.
  ///
  /// إضافة من خارج الموك-أب: اتجاه «سكينة» لا يحدد لون خطأ، وهذه القيمة
  /// اعتمدها مالك المنتج في 9 ديسمبر 2026 حتى لا يظهر الخطأ بلون زر عادي.
  final Color danger;
}

/// قيم هوية «سكينة» المعتمدة من أحمد في 9 ديسمبر 2026.
///
/// هذا الملف هو المصدر الوحيد للقيم البصرية: الألوان، الخطوط، مدة الحركة،
/// والمسافات. لا تُكتب قيمة لون أو اسم خط في أي مكان آخر في المشروع.
class TarteelTokens {
  const TarteelTokens._();

  /// الوضع النهاري.
  static const TarteelPalette light = TarteelPalette(
    background: Color(0xFFF1EADC),
    surface: Color(0xFFF8F7EF),
    text: Color(0xFF12222E),
    secondaryText: Color(0xFF54626D),
    accent: Color(0xFF1C6B66),
    danger: Color(0xFFA8452F),
  );

  /// الوضع الليلي.
  static const TarteelPalette dark = TarteelPalette(
    background: Color(0xFF0B141B),
    surface: Color(0xFF121E27),
    text: Color(0xFFEDE6D8),
    secondaryText: Color(0xFF96A8A5),
    accent: Color(0xFF6FBDB3),
    danger: Color(0xFFE08A6B),
  );

  /// خط العناوين وأسماء السور.
  ///
  /// ١٠ ديسمبر ٢٠٢٦: كان 'ReemKufi'. ملفات Reem Kufi (النسخ الثابتة المولَّدة
  /// محليًا، والملف المتغير الأصلي من Google Fonts نفسه) ترسم شريطًا أفقيًا
  /// يقطع كل كلمة عربية عند عرضها، في الويب وفي Flutter على السواء — مقيس
  /// على الملف الأصلي لا على نسختنا وحدها. الخط الأفقي في تطبيق قرآن عيب
  /// ظاهر، فالعناوين صارت بخط النصوص نفسه (IBM Plex Sans Arabic SemiBold)
  /// وهو من نفس حزمة «مَدّ» ومرخَّص OFL. ملفات Reem Kufi باقية في assets
  /// ولم تُحذف؛ يُعاد النظر لو وصلت نسخة سليمة منه.
  static const String headingFontFamily = 'IBMPlexSansArabic';

  /// خط النصوص.
  static const String bodyFontFamily = 'IBMPlexSansArabic';

  /// خط نص القرآن (Amiri، معلن في pubspec).
  static const String quranFontFamily = 'Amiri';

  /// مدة الحركة المعتمدة: تلاشي بسيط بدون ارتداد.
  static const Duration motion = Duration(milliseconds: 240);

  /// منحنى الحركة: بدون ارتداد.
  static const Curve motionCurve = Curves.easeInOut;

  /// مسافات واسعة كما في الموك-أب.
  static const double spaceXs = 8;
  static const double spaceSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  /// لون أيقونة الإشعارات الصغيرة.
  ///
  /// الإشعارات نفسها محايدة: أندرويد هو اللي بيختار سطح الإشعار، فمش بتتبع
  /// الثيم المختار. اللي بيتلوّن هو الأيقونة الصغيرة بس (`setColor`)، وبلون
  /// واحد ثابت مهما كان الثيم عشان الإشعار يفضل معروف.
  static const Color notificationIconTint = Color(0xFF2FD8A8);

  /// ارتفاع شريط التنقل العائم (سبِك v5، القسم ١٧).
  static const double navBarHeight = 62;

  /// الستارة اللي فوق الشريط: المحتوى بيمر تحتها ويتلاشى.
  static const double navScrimHeight = 106;

  /// مسافة الشريط من الجنبين ومن تحت.
  static const double navSideMargin = 16;
  static const double navBottomGap = 12;

  /// نصف قطر زوايا الشريط.
  static const double navRadius = 22;

  /// أنصاف أقطار الزوايا.
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 24;

  /// ظل البطاقات: ناعم وواسع.
  static const double shadowBlur = 18;
  static const Offset shadowOffset = Offset(0, 6);
  static const double shadowOpacity = 0.06;
}

/// لوحة الثيم الحالي كامتداد على `ThemeData`.
///
/// السبب: `ColorScheme` مافيهاش مكان للذهبي ولا لفرق «الخلفية» و«السطح»،
/// والشاشات محتاجة الاتنين (الذهب للصلاة الجاية، والسطح للبطاقات). الامتداد
/// بيتغيّر مع الثيم المختار زي أي لون تاني، فمفيش أي شاشة بتقرا اللوحة من
/// مكان ثابت.
class TarteelPaletteExtension extends ThemeExtension<TarteelPaletteExtension> {
  const TarteelPaletteExtension(this.palette);

  final TarteelPalette palette;

  @override
  TarteelPaletteExtension copyWith({TarteelPalette? palette}) =>
      TarteelPaletteExtension(palette ?? this.palette);

  @override
  TarteelPaletteExtension lerp(
      ThemeExtension<TarteelPaletteExtension>? other, double t) {
    if (other is! TarteelPaletteExtension) return this;
    return TarteelPaletteExtension(TarteelPalette(
      background: Color.lerp(palette.background, other.palette.background, t)!,
      surface: Color.lerp(palette.surface, other.palette.surface, t)!,
      text: Color.lerp(palette.text, other.palette.text, t)!,
      secondaryText:
          Color.lerp(palette.secondaryText, other.palette.secondaryText, t)!,
      accent: Color.lerp(palette.accent, other.palette.accent, t)!,
      danger: Color.lerp(palette.danger, other.palette.danger, t)!,
      gold: Color.lerp(palette.gold, other.palette.gold, t)!,
    ));
  }
}

/// اللوحة الكاملة للثيم الحالي.
extension TarteelPaletteX on BuildContext {
  /// لو الثيم مبني من `buildTarteelTheme` بيرجع لوحته بالحرف؛ لو ثيم تاني
  /// (اختبار أو شاشة معاينة) بيرجع اللوحة المطابقة للوضع الليلي/النهاري.
  TarteelPalette get tarteelPalette {
    final theme = Theme.of(this);
    final extension = theme.extension<TarteelPaletteExtension>();
    if (extension != null) return extension.palette;
    return theme.brightness == Brightness.dark
        ? TarteelTokens.dark
        : TarteelTokens.light;
  }
}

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
    this.raised,
    this.line,
    this.mutedText,
    this.accentDeep,
    this.onAccent,
    this.gold = const Color(0xFFE3BE7E),
  });

  /// خلفية الشاشات (bg.deep في جدول التوكنز).
  final Color background;

  /// لون البطاقات والأسطح (bg.surface).
  final Color surface;

  /// سطح مرتفع فوق السطح (bg.raised). الافتراضي = السطح للثيمات القديمة.
  final Color? raised;

  /// لون الخطوط والفواصل (line).
  final Color? line;

  /// لون النص الأساسي (text.primary).
  final Color text;

  /// لون النص الثانوي (text.secondary).
  final Color secondaryText;

  /// لون النص الخافت (text.muted).
  ///
  /// قاعدة استخدام مقيسة (سبِك v6 §١٨): الخافت **ما يقعدش على** bg.raised في
  /// أي ثيم — على «ليلة المحراب» بيقيس ٤٫١٥:١ على المرتفع. اللي يقعد على
  /// المرتفع هو text.secondary. القاعدة متطبّقة في الكود بـ[mutedOn]، مش
  /// بالعين.
  final Color? mutedText;

  /// تمييز أغمق (accent.deep): للحدود والحالات المضغوطة.
  final Color? accentDeep;

  /// لون النص/الأيقونة فوق التمييز المصمت (on.accent) — بيتغيّر مع كل ثيم.
  final Color? onAccent;

  /// لون التمييز والتفاعل.
  final Color accent;

  /// لون الذهبي: للصلاة الجاية والتاريخ الهجري بس (اتجاه «ليلة المحراب»).
  final Color gold;

  /// لون التنبيه والخطأ والإجراءات التدميرية.
  ///
  /// إضافة من خارج الموك-أب: اتجاه «سكينة» لا يحدد لون خطأ، وهذه القيمة
  /// اعتمدها مالك المنتج في 9 ديسمبر 2026 حتى لا يظهر الخطأ بلون زر عادي.
  final Color danger;

  /// السطح المرتفع، ولو مش محدد في اللوحة بيرجع السطح العادي.
  Color get raisedSurface => raised ?? surface;

  /// الخط، ولو مش محدد بيرجع حد نص ثانوي خفيف.
  Color get lineColor => line ?? secondaryText.withValues(alpha: 0.24);

  /// التمييز الغامق، ولو مش محدد بيرجع التمييز نفسه.
  Color get accentDeepColor => accentDeep ?? accent;

  /// النص فوق التمييز المصمت.
  Color get onAccentColor => onAccent ?? background;

  /// النص الخافت على خلفية معيّنة.
  ///
  /// ممنوع على bg.raised: بيرمي في وضع التصحيح ويرجع text.secondary في
  /// الإصدار، فالقاعدة مش بتتعتمد على عين المراجع.
  Color mutedOn(Color background) {
    assert(
      background != raisedSurface,
      'text.muted ممنوع على bg.raised (سبِك v6 §١٨): استخدم text.secondary',
    );
    if (background == raisedSurface) return secondaryText;
    return mutedText ?? secondaryText;
  }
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
    raised: Color(0xFFF8F7EF),
    onAccent: Color(0xFFF1EADC),
  );

  /// الوضع الليلي.
  static const TarteelPalette dark = TarteelPalette(
    background: Color(0xFF0B141B),
    surface: Color(0xFF121E27),
    text: Color(0xFFEDE6D8),
    secondaryText: Color(0xFF96A8A5),
    accent: Color(0xFF6FBDB3),
    danger: Color(0xFFE08A6B),
    raised: Color(0xFF121E27),
    onAccent: Color(0xFF0B141B),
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

  /// خط **نص المصحف فقط** (Amiri، معلن في pubspec).
  ///
  /// **القاعدة (١٧ ديسمبر ٢٠٢٦):** `quranFontFamily` للنص المصحف، و
  /// `bodyFontFamily` لكل حاجة تانية — **حتى لو كانت آية على كارت أو اسم من
  /// أسماء الله الحسنى.**
  ///
  /// السبب مقاس مش ذوق: Amiri بيرتّب الحركات على ترتيب المصحف، فالنص
  /// المكتوب بترتيب تاني بتطلع حركاته متزحزحة عن الحروف. اتقاس على كارت
  /// «آية اليوم» (Amiri متزحزح، IBM Plex راكب) وعلى متن الحديث. الأمانة
  /// البصرية أهم من التقاليد الخطية لما الخط مش بيركّب الحركات.
  static const String quranFontFamily = 'Amiri';

  /// مدة الحركة المعتمدة: تلاشي بسيط بدون ارتداد.
  static const Duration motion = Duration(milliseconds: 240);

  /// منحنى الحركة: بدون ارتداد.
  static const Curve motionCurve = Curves.easeInOut;

  /// نص الترجمة: ١٤sp بارتفاع سطر ١٫٦ (قرار المراجعة ١٦ ديسمبر ٢٠٢٦).
  ///
  /// الاختبارات بتقرا نفس الثابتين، فأي تغيير في المقاس مش بيبقى اختبار كدّاب.
  static const double translationFontSize = 14;
  static const double translationLineHeight = 1.6;

  /// مسافات واسعة كما في الموك-أب.
  static const double spaceXs = 8;
  static const double spaceSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  /// تعبئة التمييز الخفيفة (accent.wash) وحدّها، من جدول التوكنز v6 §١٨.
  static const double accentWashOpacity = 0.10;

  /// غسيل تبويب التنقل المختار (١٦ ديسمبر ٢٠٢٦).
  ///
  /// الشريط بقى بحدّ واحد بس (حدّ الشريط)، فالحبّة لازم تفصل نفسها بالتعبئة
  /// لوحدها. القيدين اللي بيحدّدوا الرقم:
  ///
  /// * **الفصل** (الحبّة ÷ الشريط): ٠٫١٠ → ١٫١٥–١٫٢٢ (خافت) · ٠٫١٤ → ١٫٢٣–١٫٣٥.
  /// * **اللافتة** (التمييز على الحبّة، ١١٫٥px فمحتاجة ٤٫٥): عند ٠٫١٤ أضيق
  ///   هامش ٤٫٥٩ (نيلي) · عند ٠٫١٦ ينزل ٤٫٤٦ · عند ٠٫١٨ ينزل ٤٫٢٧.
  ///
  /// فوق ٠٫١٤ بيتحسّن الفصل وبيقع نص نيلي، فالرقم اللي وقفنا عنده **٠٫١٤**:
  /// أقصى فصل ممكن من غير ما اللافتة تنزل تحت ٤٫٥ في أي ثيم.
  static const double navPillWashOpacity = 0.14;
  static const double accentWashBorderOpacity = 0.22;

  /// لون أيقونة الإشعارات الصغيرة.
  ///
  /// الإشعارات نفسها محايدة: أندرويد هو اللي بيختار سطح الإشعار، فمش بتتبع
  /// الثيم المختار. اللي بيتلوّن هو الأيقونة الصغيرة بس (`setColor`)، وبلون
  /// واحد ثابت مهما كان الثيم عشان الإشعار يفضل معروف.
  static const Color notificationIconTint = Color(0xFF2FD8A8);

  /// لون كارت إشعار المشغّل (`AudioServiceConfig.notificationColor`).
  ///
  /// ١٧ ديسمبر ٢٠٢٦: من غير لون مثبّت، أندرويد بياخد اللون الديناميكي من
  /// خلفية الشاشة، فالكارت طلع برتقالي/خوخي مش أخضر ترتيل. القيمة دي هي
  /// أكسنت ثيم «ورق» (`kWaraqTheme.palette.accent`) — أغمق من
  /// `notificationIconTint` عشان يبان على سطح الإشعار الفاتح والغامق.
  static const Color notificationAccent = Color(0xFF0B6B52);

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

  // الظل ما بقاش ثابت (١٦ ديسمبر ٢٠٢٦): بيتحسب من سطوع الخلفية في
  // `TarteelShadow`، فالثيم الجديد بياخد ظله لوحده.

  /// ستارة (scrim) فوق محتوى: قيمتين بس، وحدة للفاتح ووحدة للغامق.
  ///
  /// ١٦ ديسمبر ٢٠٢٦: كانت القيمتين مكتوبتين بإيد في `verse_options_card`
  /// (سطرين، كل واحدة مرتين). القيمتين دول هما المقاسين على الثيمين، فأي
  /// ستارة جديدة تقرا منهم بدل ما تطلع رقم خامس.
  static const Color scrimLight = Color(0x5716211D);
  static const Color scrimDark = Color(0x9E030A08);

  /// الستارة حسب سطوع السطح اللي فوقه.
  static Color scrimFor(Brightness brightness) =>
      brightness == Brightness.dark ? scrimDark : scrimLight;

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

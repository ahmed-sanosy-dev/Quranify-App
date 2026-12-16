import 'package:flutter/material.dart';

import 'tarteel_theme.dart';
import 'tarteel_tokens.dart';

/// الظل بيتحسب من سطوع الخلفية — معادلة واحدة، مش جدول أرقام.
///
/// **قرار المراجعة (١٦ ديسمبر ٢٠٢٦):** المصمّم مايديش جدول ظلال لكل ثيم،
/// يدّي معادلة، والكود ينفّذ نفس المعادلة. السبب إن التطبيق بيفتح ثيم جديد
/// من غير ما حد يفتكر يضيف صف في الجدول.
///
/// المعادلة (نفس حروف المصمّم):
/// ```
/// L       = 0.2126R + 0.7152G + 0.0722B      (قنوات مفكوكة 0..1)
/// t       = clamp((L - 0.060) / 0.874, 0, 1)
/// alpha   = 0.50 - 0.40t
/// blur    = 44   - 20t
/// offsetY = 20   - 12t
/// color   = rgba(overlayInk, alpha)
/// shadowSm = نفس المعادلة × 0.7
/// ```
/// المرجعيات من **خلفيات الشاشة الحقيقية** في `app_themes.dart`، مش من
/// `bg.deep` في جدول التوكنز (الظل مش بيقع على `bg.deep`):
///
/// * ليلة المحراب `#06120F` → `L≈0.060` → t=0 → alpha ٠٫٥٠ · blur ٤٤ · y ٢٠
/// * ورق المصحف  `#F4EEE0` → `L≈0.934` → t=1 → alpha ٠٫١٠ · blur ٢٤ · y ٨
///
/// الطرفين بيطلعوا بالظبط على ٠ و١، فالمعادلة شغالة على المدى اللي التطبيق
/// بيستخدمه فعلًا بدل مدى نظري.
class TarteelShadow {
  const TarteelShadow._();

  /// سطوع نسبي بمعاملات WCAG (نفس معاملات المصمّم).
  static double luminanceOf(Color color) =>
      0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b;

  /// `t` في المعادلة: ٠ على ليلة المحراب، ١ على ورق المصحف.
  static double tOf(Color background) =>
      ((luminanceOf(background) - 0.060) / 0.874).clamp(0.0, 1.0);

  /// ظل السطح على خلفية معيّنة. `small` بيضرب ألفا وblur وoffset في ٠٫٧.
  static BoxShadow of(
    Color background,
    Color ink, {
    bool small = false,
  }) {
    final t = tOf(background);
    final k = small ? 0.7 : 1.0;
    return BoxShadow(
      color: ink.withValues(alpha: (0.50 - 0.40 * t) * k),
      blurRadius: (44 - 20 * t) * k,
      offset: Offset(0, (20 - 12 * t) * k),
    );
  }
}

extension TarteelShadowX on BuildContext {
  /// لون الظل: أسود دايمًا، مش `overlayInk`.
  ///
  /// **اتقاس بالبكسل (١٦ ديسمبر ٢٠٢٦):** على ليلة المحراب، الشريط تحته كان
  /// `#828887` على خلفية `#06120f` — يعني الظل **أفتح** من اللي بيقع عليه
  /// بـ~٥٠ مرة في السطوع. السبب إن `overlayInk` أبيض على الثيمات الغامقة،
  /// فالظل طلع هالة بيضا مش ظل. على ورق المصحف كان `#dedacd` على `#f4eee0`
  /// (أغمق ✓).
  ///
  /// الظل بيعتّم، فلوّنه أسود. نفس الألفا والـblur والـoffset بتاعة المعادلة،
  /// اللي اتغيّر هو الحبر بس. وعلى الغامق الظل الأسود شبه مش باين — وده صح:
  /// الثيم الغامق بياخد ارتفاعه من سطوع السطح مش من الظل.
  static const Color shadowInk = Color(0xFF000000);

  /// ظل الأسطح العائمة (كارت الجولة، خيارات الآية، المشغّل، شريط التنقل).
  BoxShadow get tarteelShadow =>
      TarteelShadow.of(tarteelPalette.background, shadowInk);

  /// نفس الظل مصغّر (×٠٫٧) للحاويات الصغيرة.
  BoxShadow get tarteelShadowSm =>
      TarteelShadow.of(tarteelPalette.background, shadowInk, small: true);
}

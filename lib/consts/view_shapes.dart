/// أشكال شاشة السور وبطاقة المشغّل (قرار أحمد 9 ديسمبر 2026).
///
/// كل شكل متاح للمستخدم كاختيار من الإعدادات، والافتراضي هو [current] حتى لا
/// يتغيّر شكل التطبيق تحت من تعوّد عليه. الأسماء المحفوظة في التخزين هي
/// `EnumName.name`، فلا تُغيّر هذه الأسماء بعد الإصدار.
library;

/// شكل قائمة السور.
enum SurahListShape {
  /// الشكل الحالي: بطاقات فيها إطار النجمة وزر القلب.
  current,

  /// بطاقات هادئة: نجمة صغيرة، الاسم العربي كبير والإنجليزي تحته.
  cards,

  /// قائمة مسطّرة: صفوف بفواصل رقيقة، القلب في آخر الصف.
  flat,

  /// شبكة مصغّرة: عمودان، القلب في ركن البطاقة.
  grid,
}

/// شكل بطاقة المشغّل.
enum PlayerShape {
  /// الشكل الحالي: غلاف داخل إطار مع أزرار التحكم أسفله.
  current,

  /// غلاف كامل يغطي الشاشة والنصوص فوقه.
  fullCover,

  /// بطاقة عائمة في وسط الشاشة.
  floating,

  /// بسيط مفتوح: غلاف صغير وأزرار دائرية على خلفية الشاشة.
  minimal,
}

/// يحوّل اسمًا محفوظًا إلى شكل قائمة السور، ويرجع للافتراضي عند أي قيمة غير معروفة.
SurahListShape surahListShapeFromName(String? name) {
  for (final shape in SurahListShape.values) {
    if (shape.name == name) return shape;
  }
  return SurahListShape.current;
}

/// يحوّل اسمًا محفوظًا إلى شكل المشغّل، ويرجع للافتراضي عند أي قيمة غير معروفة.
PlayerShape playerShapeFromName(String? name) {
  for (final shape in PlayerShape.values) {
    if (shape.name == name) return shape;
  }
  return PlayerShape.current;
}

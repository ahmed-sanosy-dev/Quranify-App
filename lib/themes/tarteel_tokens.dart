/// مكان القيم البصرية لهوية ترتيل.
///
/// هذا الملف مخصَّص لتجميع ألوان الهوية وأحجامها في مكان واحد، بحيث تُملأ
/// القيم مرة واحدة بعد اختيار أحمد للاتجاه البصري. لا تُملأ أي قيمة هنا قبل
/// ذلك، ولا يُستهلك هذا الملف في الثيمات بعد: الاستهلاك يحدث في خطوة الهوية
/// البصرية مع استبدال الاستخدامات المباشرة للألوان.
class TarteelTokens {
  const TarteelTokens._();

  /// لون الخلفية الأساسي (فارغ حتى اعتماد اللوحة).
  static const String surfaceToken = 'tarteel.surface';

  /// لون النص الأساسي.
  static const String onSurfaceToken = 'tarteel.onSurface';

  /// اللون المميّز للتفاعل.
  static const String accentToken = 'tarteel.accent';
}

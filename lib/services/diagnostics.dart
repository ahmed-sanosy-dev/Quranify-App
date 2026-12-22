import 'dart:io';

/// هل التشخيص شغال في النسخة دي؟
///
/// ٢٢ ديسمبر ٢٠٢٦ — قرار المشرف: **مفيش مجسّات في نسخة بياخدها المستخدم.**
/// المجسّات (FrameTiming probe + شجرة الدلالات) بتغيّر السلوك تحت نفس الظروف
/// اللي بتقيسها، وبتخلي تقرير العطل ضجيج.
///
/// القاعدة:
///  - `DIAG` في البناء (`--dart-define=DIAG=true`) → شغال. البناء العادي
///    (اللي بيطلع للمستخدم) مش بيحدده، فالافتراضي **مقفول**.
///  - كمان ملف علامة على الجهاز (`/sdcard/tarteel_diag`) → شغال. ده بيخلي
///    أداة المحاكي تشغّل التشخيص على نفس الـAPK المنشور من غير بناء تاني.
///
/// والدليل إنه مقفول في النسخة المنشورة: أول سطر في logcat بيقول
/// `diagnostics_enabled=false` — من الـartifact، مش من الكود.
const bool kDiagnosticsBuildDefault =
    bool.fromEnvironment('DIAG', defaultValue: false);

/// مسار علامة التشخيص على الجهاز (أداة المحاكي بتعملها قبل التشغيل).
const String kDiagnosticsFlagPath = '/sdcard/tarteel_diag';

bool diagnosticsEnabled() {
  if (kDiagnosticsBuildDefault) return true;
  try {
    return File(kDiagnosticsFlagPath).existsSync();
  } on Exception {
    return false;
  } on Error {
    return false;
  }
}

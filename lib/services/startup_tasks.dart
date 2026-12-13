import 'dart:async';
import 'dart:developer' as developer;

/// يشغّل مهمة بدء تطبيق من غير ما توقف اللي بعدها.
///
/// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): الودجت عمره ما استلم محتوى —
/// `/data/data/com.tarteel.app/shared_prefs/tarteel_widget.xml` مش موجود،
/// ومفيش سطر `widget update ok len=` في اللوج. مهام البدء كانت كلها
/// `unawaited(...)` متتابعة في نفس الـcallback، فأي مهمة بترمي **متزامن**
/// بتقطع الـcallback والباقي ما بيتنفذش (تحديث الودجت كان آخرهم).
///
/// كل مهمة بتتشغّل هنا في `try` لوحدها، والفشل بيتسجل بدل ما يضيع.
void startSafely(
  Future<void> Function() task, {
  String name = 'startup',
}) {
  try {
    unawaited(task().catchError((Object error, StackTrace stack) {
      developer.log('$name failed: $error',
          name: 'tarteel.startup', error: error, stackTrace: stack);
    }));
  } catch (error, stack) {
    // فشل متزامن قبل ما ترجع الـFuture: بنسجله ونكمل.
    developer.log('$name threw: $error',
        name: 'tarteel.startup', error: error, stackTrace: stack);
  }
}

// مهام بدء التطبيق معزولة عن بعضها.
//
// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): الودجت عمره ما استلم محتوى — مفيش ملف
// prefs ومفيش سطر `widget update ok`. المهام كانت `unawaited(...)` متتابعة،
// فأي مهمة بترمي متزامن بتقطع الـcallback والباقي ما بيتنفذش (تحديث الودجت
// كان آخرهم).
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/startup_tasks.dart';

void main() {
  test('مهمة بترمي متزامن ما بتمنعش اللي بعدها', () async {
    final ran = <String>[];

    startSafely(() async => ran.add('widget'), name: 'widget');
    startSafely(() => throw StateError('boom'), name: 'bad');
    startSafely(() async => ran.add('adhan'), name: 'adhan');

    await Future<void>.delayed(Duration.zero);
    expect(ran, <String>['widget', 'adhan'],
        reason: 'الفشل معزول: الباقي بيكمل');
  });

  test('مهمة بترجع Future فاشل ما بتكسرش اللي بعدها', () async {
    final ran = <String>[];

    startSafely(() async {
      ran.add('widget');
      throw StateError('async boom');
    }, name: 'widget');
    startSafely(() async => ran.add('speed'), name: 'speed');

    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(ran, <String>['widget', 'speed']);
  });
}

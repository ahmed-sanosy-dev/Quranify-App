// R2/C-K1 (١١ ديسمبر ٢٠٢٦): «اقرأ ورد النهاردة» كان بيفتح المصحف، الصفحة
// بتتسجل في المتجر المفرد، لكن شاشة الختمة كانت بتفضل «٠ من ٦٠٤» لأنها
// بتستعمل نسخة متجر خاصة بيها ومش بتعيد التحميل بعد الرجوع.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/services/khatma_run.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('تسجيل صفحة في المتجر المفرد بيبان في شاشة الختمة بعد الرجوع',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = KhatmaRunsStore();
    if (getIt.isRegistered<KhatmaRunsStore>()) {
      getIt.unregister<KhatmaRunsStore>();
    }
    getIt.registerSingleton<KhatmaRunsStore>(store);
    await store.load();
    await store.start(totalDays: 30);

    await tester.pumpWidget(MaterialApp(home: KhatmaPage(store: store)));
    await tester.pump(const Duration(milliseconds: 200));

    // صفحة المصحف بتسجل في نفس المتجر المفرد.
    await getIt<KhatmaRunsStore>().recordPageRead(1);

    // شاشة الختمة بتعيد التحميل وبتعرض ١.
    await tester.pumpWidget(MaterialApp(home: KhatmaPage(store: store)));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('١ من'), findsWidgets,
        reason: 'الصفحة المسجلة لازم تظهر في الشاشة');
  });
}

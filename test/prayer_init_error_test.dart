// فشل تجهيز المواقيت: الشاشة بتقول إن فيه مشكلة وبعدها زرار إعادة محاولة —
// مش سبينر بيلف للأبد.
//
// السبب (١٦ ديسمبر ٢٠٢٦): `_init` كانت بتنادي أربع حاجات بلا `try/catch`،
// وأي استثناء كان بيسيب `_ready = false`، و`body` بتبقى سبينر لا نهائي.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('إعدادات بترمي ⇒ حالة خطأ وزرار إعادة محاولة، مش سبينر',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // إعدادات بتفشل في القراءة أول مرة، وبتنجح بعد كده — عشان نجرّب
    // «إعادة المحاولة» كمان.
    var attempts = 0;
    final settings = PrayerSettings(prefs: () async {
      attempts++;
      if (attempts == 1) throw StateError('prefs down');
      return SharedPreferences.getInstance();
    });

    await tester.pumpWidget(MaterialApp(
      home:
          PrayerTimesPage(settings: settings, now: DateTime(2026, 12, 16, 12)),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(kPrayerInitErrorTitle), findsOneWidget,
        reason: 'فشل التجهيز لازم يبان كرسالة، مش سبينر');
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(kPrayerInitRetry), findsOneWidget);
    expect(find.textContaining('الاتصال'), findsNothing,
        reason: 'المواقيت بتتحسب على الجهاز — مفيش ذكر للاتصال');

    // إعادة المحاولة بتنجح وبتشيل حالة الخطأ.
    await tester.tap(find.text(kPrayerInitRetry));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(kPrayerInitErrorTitle), findsNothing,
        reason: 'بعد إعادة المحاولة الشاشة رجعت طبيعية');
  });
}

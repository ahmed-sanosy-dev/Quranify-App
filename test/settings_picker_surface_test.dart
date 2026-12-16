// صفوف الاختيار (اختيار الترجمة واختيار طريقة الحساب/العصر)
// بقت من لغة الأسطح: ٥٢dp + خط فاصل، والاختيار علامة على الشمال.
//
// ليه ده مش تجميل: الصفوف دي كانت `ListTile` بارتفاع متغيّر، فقائمة من
// تلات اختيارات كانت بتطلع بثلاث أطوال مختلفة، والعلامة على اليمين في
// RTL بينما كل صف اختيار تاني في التطبيق علامته على الشمال.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('اختيار طريقة الحساب: صفوف SurfaceRow بعلامة اختيار',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      home: PrayerTimesPage(
        settings: PrayerSettings(),
        now: DateTime(2026, 12, 16, 12),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // نفتح اختيار طريقة الحساب.
    final row = find.text('طريقة الحساب');
    expect(row, findsOneWidget, reason: 'صف «طريقة الحساب» مش موجود');
    await tester.tap(row);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final rows = find.byType(SurfaceRow);
    expect(rows, findsWidgets, reason: 'قائمة الاختيار مش من لغة الأسطح');
    expect(tester.getSize(rows.first).height,
        SurfaceTokens.rowHeight + SurfaceTokens.hairline,
        reason: 'ارتفاع صف الاختيار مش ٥٢ + خط');
  });
}

// صفوف إعدادات شاشة المواقيت بقت من لغة الأسطح: ٥٢dp بقرص ٢٧.
//
// قبل كده كانت ListTile بارتفاع متغيّر وأيقونة ١٧ عريانة، فالصفوف كانت
// بأطوال مختلفة حسب طول القيمة — والتصميم بيقول صف واحد بمسافة واحدة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// يحط قطعة في شاشة عربية على ٣٩٠×٨٤٤ بنفس الثيم الافتراضي.
Future<void> pumpIn(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('ar'),
    home: Scaffold(body: child),
  ));
  await tester.pump();
}

void main() {
  testWidgets('صفوف إعدادات المواقيت: ٥٢dp وقرص ٢٧', (tester) async {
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

    final location = find.text('الموقع');
    expect(location, findsOneWidget, reason: 'صف «الموقع» مش موجود');

    final row =
        find.ancestor(of: location, matching: find.byType(SurfaceRow)).first;
    final rowSize = tester.getSize(row);
    expect(rowSize.height, SurfaceTokens.rowHeight,
        reason: 'ارتفاع صف الإعدادات ${rowSize.height} مش ٥٢');

    // القرص: ٢٧×٢٧.
    final disc = find.descendant(
      of: row,
      matching: find.byWidgetPredicate((widget) =>
          widget is Container &&
          widget.constraints?.maxWidth == SurfaceTokens.rowDisc),
    );
    expect(disc, findsOneWidget, reason: 'الصف مالوش قرص ٢٧');
    expect(tester.getSize(disc).width, SurfaceTokens.rowDisc);
  });

  // ليه القيمة مش بتتقصّر في سطر واحد: «رابطة العالم الإسلامي» عشرين حرف،
  // ولو اتقصّت عند «الإسلا…» المستخدم مش عارف هو على أي طريقة حساب. فالعنوان
  // بيتقصّر والقيمة بتلف سطرين (مراجعة ١٦ ديسمبر ٢٠٢٦).
  testWidgets('قيمة طويلة في الصف بتلف سطرين مش بتتقصّر في سطر',
      (tester) async {
    await pumpIn(
      tester,
      const SurfaceRow(
        title: 'طريقة الحساب',
        subtitle: 'رابطة العالم الإسلامي',
      ),
    );
    final value = tester.widget<Text>(find.text('رابطة العالم الإسلامي'));
    expect(value.maxLines, 2, reason: 'القيمة بتتقصّر في سطر واحد');

    // وقيمة أطول من مساحة الصف بتلف، مش بتتقصّر.
    const long = 'رابطة العالم الإسلامي — الطريقة المعتمدة في مصر والسودان';
    await pumpIn(
      tester,
      const SurfaceRow(title: 'طريقة الحساب', subtitle: long),
    );
    expect(tester.getSize(find.text(long)).height, greaterThan(14),
        reason: 'القيمة الطويلة لسه في سطر واحد متقصّر');
  });

  testWidgets('صفوف الصلوات الخمس: ٥٢dp ومفتاح الأذان جوّاهم', (tester) async {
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

    for (final prayer in <String>[
      'الفجر',
      'الظهر',
      'العصر',
      'المغرب',
      'العشاء'
    ]) {
      final label = find.text(prayer);
      expect(label, findsOneWidget, reason: 'صف «$prayer» مش موجود');
      final row =
          find.ancestor(of: label, matching: find.byType(SurfaceRow)).first;
      // ٥٢ محتوى + ١ خط فاصل = ٥٣ للصف الكامل. الخط جزء من الصف مش زيادة
      // على المسافة بين الصفوف.
      expect(tester.getSize(row).height,
          SurfaceTokens.rowHeight + SurfaceTokens.hairline,
          reason: 'ارتفاع صف «$prayer» مش ٥٢ + خط ١');
      expect(
        find.descendant(of: row, matching: find.byType(Switch)),
        findsOneWidget,
        reason: 'مفتاح الأذان مش جوّه صف «$prayer»',
      );
    }
  });
}

// ١٦ ديسمبر ٢٠٢٦: صفوف الصلوات الخمس بقت من لغة الأسطح — نفس الـ٥٢dp،
// ومفتاح الأذان لسه جوّاه بنفس تسمية قارئ الشاشة.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/quran_text_source.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/about_screen.dart';
import 'package:quran_fi/pages/screens_b/licenses_screen.dart';

/// «التراخيص والإسناد»: إسنادات المصادر (تنزيل، الأذكار، الإذاعات، التلاوات)
/// ظاهرة كما تشترطها تراخيصها — النصوص انتقلت من `about_page` للصفحة دي
/// قبل مسحه. وروابط الدعم ظاهرة كأسماء واضحة في «عن التطبيق».
void main() {
  /// الشاشة طويلة (نص إسناد كامل) — نكبر الفيو عشان `ListView` يبني كل حاجة.
  void sizeTall(WidgetTester tester) {
    tester.view.physicalSize = const Size(600, 30000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget host(Widget child) => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: child,
      );

  testWidgets('إسناد الأحاديث والإذاعات والتلاوات ظاهر', (tester) async {
    sizeTall(tester);
    await tester.pumpWidget(host(const LicensesScreenB()));
    await tester.pumpAndSettle();

    expect(find.textContaining('fawazahmed0/hadith-api'), findsWidgets);
    expect(find.textContaining('Unlicense'), findsWidgets);
    expect(find.textContaining('Public Domain Mark 1.0'), findsWidgets);
    expect(find.textContaining('mp3quran.net'), findsWidgets);
    expect(find.text('fawazahmed0/hadith-api (Unlicense)'), findsOneWidget);
  });

  testWidgets('روابط الدعم معروضة كأسماء قابلة للضغط', (tester) async {
    tester.view.physicalSize = const Size(600, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(host(const AboutScreenB()));
    await tester.pumpAndSettle();

    expect(find.text(SbStrings.aboutSupportDevValue), findsOneWidget);
    expect(find.text(SbStrings.aboutSupportPersonalValue), findsOneWidget);
    // علامة @ كانت بتظهر في آخر السطر بسبب RTL، فاتشالت من الاسم خالص.
    expect(find.textContaining('@'), findsNothing);
    // رابط خام لا يُعرض كنص.
    expect(find.text(kSupportDevUrl), findsNothing);
    expect(find.text(kSupportPersonalUrl), findsNothing);
    // كل صف رابط قابل للضغط.
    final tappable = find.ancestor(
      of: find.text(SbStrings.aboutSupportDevValue),
      matching: find.byType(InkWell),
    );
    expect(tappable, findsWidgets);
  });

  testWidgets('إسناد تنزيل ظاهر بعد دمج نص المصحف', (tester) async {
    expect(kQuranTextFromTanzil, isTrue);
    sizeTall(tester);
    await tester.pumpWidget(host(const LicensesScreenB()));
    await tester.pumpAndSettle();
    expect(find.text('مصدر نص القرآن'), findsOneWidget);
    expect(find.text('tanzil.net'), findsOneWidget);
  });

  // FR-25: شروط إعادة التوزيع ومصدر الصوت موثّقان في التطبيق نفسه أيضًا.
  testWidgets('إسناد التلاوات إلى mp3quran.net ورابط شروطه ظاهران',
      (tester) async {
    sizeTall(tester);
    await tester.pumpWidget(host(const LicensesScreenB()));
    await tester.pumpAndSettle();
    expect(find.text('إسناد التلاوات'), findsOneWidget);
    expect(find.text('mp3quran.net'), findsOneWidget);
    expect(find.text('mp3quran.net/privacy'), findsOneWidget);
    expect(find.text(kMp3QuranTermsUrl), findsNothing);
  });

  testWidgets('إسناد الأذكار إلى SakinaDevGroup ظاهر', (tester) async {
    sizeTall(tester);
    await tester.pumpWidget(host(const LicensesScreenB()));
    await tester.pumpAndSettle();
    expect(find.text('إسناد الأذكار'), findsOneWidget);
    expect(
        find.text(
            'Duas & Azkar with Translation and Transliteration, SAKINA DevGroup'),
        findsOneWidget);
  });

  // إسناد OpenDua نص شرط ترخيصه: لازم يتعرض حرفيًا، مش اسم المكتبة بس.
  testWidgets('نص إسناد OpenDua الرسمي موجود حرفيًا', (tester) async {
    sizeTall(tester);
    await tester.pumpWidget(host(const LicensesScreenB()));
    await tester.pumpAndSettle();
    expect(find.textContaining('OpenDua'), findsWidgets);
    expect(find.text('opendua.org'), findsOneWidget);
    // البلوك مطوي افتراضيًا زي ما كان في `about_page`: النص بيظهر بالفتح،
    // والمهم إنه موجود فعلًا مش اسم المكتبة بس.
    await tester.tap(find.byKey(const ValueKey<String>('opendua-attribution')));
    await tester.pumpAndSettle();
    expect(find.text(kOpenDuaAttributionEnglish), findsOneWidget,
        reason: 'نص إسناد OpenDua لازم يتعرض حرفيًا كما تنشره المكتبة');
  });
}

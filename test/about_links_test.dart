import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/quran_text_source.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/about_page.dart';

/// «عن التطبيق»: روابط الدعم تُعرض بأسماء واضحة قابلة للضغط، وإسنادات
/// المصادر (تنزيل، الأذكار، التلاوات) ظاهرة كما تشترطها تراخيصها.
void main() {
  Widget wrap() => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: const AboutPage(),
      );

  testWidgets('إسناد الأحاديث والإذاعات والتلاوات ظاهر', (tester) async {
    tester.view.physicalSize = const Size(600, 3600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.textContaining('fawazahmed0/hadith-api'), findsWidgets);
    expect(find.textContaining('Unlicense'), findsWidgets);
    expect(find.textContaining('Public Domain Mark 1.0'), findsWidgets);
    expect(find.textContaining('mp3quran.net'), findsWidgets);
    expect(
        find.text('fawazahmed0/hadith-api (Unlicense)'), findsOneWidget);
  });

  testWidgets('روابط الدعم معروضة كأسماء قابلة للضغط', (tester) async {
    // الشاشة طويلة حتى تُبنى أقسام القائمة كلها (ListView يبني الظاهر فقط).
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('إنستجرام: ADSY DEV'), findsOneWidget);
    expect(find.text('إنستجرام: Ahmed_AL_Sanosy'), findsOneWidget);
    // علامة @ كانت بتظهر في آخر السطر بسبب RTL، فاتشالت من الاسم خالص.
    expect(find.textContaining('@'), findsNothing);
    // رابط خام لا يُعرض كنص.
    expect(find.text(kSupportDevUrl), findsNothing);
    expect(find.text(kSupportPersonalUrl), findsNothing);
    // كل صف رابط قابل للضغط.
    final tappable = find.ancestor(
      of: find.text('إنستجرام: ADSY DEV'),
      matching: find.byType(InkWell),
    );
    expect(tappable, findsOneWidget);
  });

  testWidgets('إسناد تنزيل ظاهر بعد دمج نص المصحف', (tester) async {
    expect(kQuranTextFromTanzil, isTrue);
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('مصدر نص القرآن'), findsOneWidget);
    expect(find.text('tanzil.net'), findsOneWidget);
  });

  // FR-25: شروط إعادة التوزيع ومصدر الصوت موثّقان في التطبيق نفسه أيضًا.
  testWidgets('إسناد التلاوات إلى mp3quran.net ورابط شروطه ظاهران',
      (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('إسناد التلاوات'), findsOneWidget);
    expect(find.text('mp3quran.net'), findsOneWidget);
    expect(find.text('mp3quran.net/privacy'), findsOneWidget);
    expect(find.text(kMp3QuranTermsUrl), findsNothing);
  });

  testWidgets('إسناد الأذكار إلى SakinaDevGroup ظاهر', (tester) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('إسناد الأذكار'), findsOneWidget);
    expect(
      find.text(
          'Duas & Azkar with Translation and Transliteration, SAKINA DevGroup'),
      findsOneWidget);
  });
}

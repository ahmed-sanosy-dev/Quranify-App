import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/quran_text_source.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/about_page.dart';

/// «عن التطبيق»: روابط الدعم تُعرض بأسماء واضحة قابلة للضغط، ولا يوجد
/// إسناد نص قرآني قبل دمج نص تنزيل.
void main() {
  Widget wrap() => MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ar'),
        home: const AboutPage(),
      );

  testWidgets('روابط الدعم معروضة كأسماء قابلة للضغط', (tester) async {
    // الشاشة طويلة حتى تُبنى أقسام القائمة كلها (ListView يبني الظاهر فقط).
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();

    expect(find.text('ADSY DEV على إنستجرام'), findsOneWidget);
    expect(find.text('Ahmed_AL_Sanosy على إنستجرام'), findsOneWidget);
    // رابط خام لا يُعرض كنص.
    expect(find.text(kSupportDevUrl), findsNothing);
    expect(find.text(kSupportPersonalUrl), findsNothing);
    // كل صف رابط قابل للضغط.
    final tappable = find.ancestor(
      of: find.text('ADSY DEV على إنستجرام'),
      matching: find.byType(InkWell),
    );
    expect(tappable, findsOneWidget);
  });

  testWidgets('إسناد تنزيل مخفي قبل دمج النص', (tester) async {
    expect(kQuranTextFromTanzil, isFalse);
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(wrap());
    await tester.pumpAndSettle();
    expect(find.text('مصدر نص القرآن'), findsNothing);
    expect(find.text('tanzil.net'), findsNothing);
  });
}

// بحث الأذكار بالحروف اللاتينية: النقل في المصدر فيه ماكرون ونقاط تحت الحروف
// (Aṣbaḥnā)، والبحث اللي بيكتبه المستخدم عادي (asbahna) لازم يلاقيه.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/services/arabic_search.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  test('التطبيع بيشيل علامات النقل اللاتيني', () {
    expect(normalizeArabicForSearch('Aṣbaḥnā'), 'asbahna');
    expect(normalizeArabicForSearch('al-ḥamdu lillāh'), 'al-hamdu lillah');
    expect(normalizeArabicForSearch('ʿalā'), 'ala');
  });

  test('arabicContains بيلاقي النقل العادي في النص المزوّد', () {
    const text = 'Asbahnā wa asbahalmulku lil-lāh walhamdu lillāh';
    expect(arabicContains(text, 'asbahna'), isTrue);
    expect(arabicContains(text, 'alhamdu'), isTrue);
    expect(arabicContains(text, 'lillah'), isTrue);
    expect(arabicContains(text, 'zaytun'), isFalse);
  });

  testWidgets('بحث الأذكار بيكتب لاتيني بسيط ويلاقي الذكر', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: const AzkarPage(),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(
            const Duration(milliseconds: 25),
          ));
      await tester.pump();
    }

    await tester.enterText(find.byType(TextField), 'asbahna');
    await tester.pump();

    expect(find.text('مفيش نتايج'), findsNothing);
  });
}

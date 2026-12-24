// إسناد الترجمة في «عن التطبيق»: بيتقرا من `meta.json` (ناشر ونسخة)، وبيتعرض
// كامل — مفيش سطر واحد بنقاط، ومفيش قص على أرخص جهاز (٣٢٠dp).
//
// الملف ده مستقل عن `about_links_test.dart` عن قصد: الصفحة بتحمّل بيانات
// الترجمة بشكل غير متزامن، والقيمة المتخزنة من اختبار سابق بتخلي الاختبار
// التالي يشوف الشاشة قبل ما البيانات توصل.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/screens_b/licenses_screen.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('الإسناد كامل: الناشر والنسخة من meta.json، بلا قص',
      (tester) async {
    tester.view.physicalSize = const Size(320, 20000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      home: const LicensesScreenB(),
    ));
    await tester.pumpAndSettle();

    // ٢١ ديسمبر ٢٠٢٦: الافتراضي بقى عربي (المختصر في التفسير)، فالإسناد
    // اللي بيظهر هو إسناد المركز — النسبة للمؤلف مش اختيارية.
    final publisher = kArabicMukhtasarMeta.publisher;
    final version = kArabicMukhtasarMeta.version;

    final attribution = find.textContaining(publisher);
    expect(attribution, findsWidgets,
        reason: 'اسم الناشر لازم يظهر زي ما هو في meta.json');
    for (final element in attribution.evaluate()) {
      final text = element.widget as Text;
      expect(text.maxLines, isNull,
          reason: 'الإسناد لازم يتعرض كامل، مش سطر واحد بنقاط');
      expect(text.overflow, isNot(TextOverflow.ellipsis));
    }
    expect(find.textContaining(version), findsWidgets,
        reason: 'رقم النسخة لاتيني على كل سطح — معرّف مش عدد');
    expect(find.textContaining(arabicDigits(version)), findsNothing);
  });

  testWidgets('اللي اختار الإنجليزية بيشوف إسناد الناشر الإنجليزي',
      (tester) async {
    SharedPreferences.setMockInitialValues(
      <String, Object>{'translationKey': 'english_saheeh'},
    );
    tester.view.physicalSize = const Size(320, 20000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      home: const LicensesScreenB(),
    ));
    await tester.pumpAndSettle();

    final meta = jsonDecode(
      File('assets/translations/english_saheeh/meta.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(find.textContaining(meta['publisher'] as String), findsWidgets);
    expect(find.textContaining(kArabicMukhtasarMeta.publisher), findsNothing);
  });
}

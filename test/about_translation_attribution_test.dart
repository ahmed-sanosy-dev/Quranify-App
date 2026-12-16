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
import 'package:quran_fi/pages/about_page.dart';

void main() {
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
      home: const AboutPage(),
    ));
    await tester.pumpAndSettle();

    final meta = jsonDecode(
      File('assets/translations/english_saheeh/meta.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final publisher = meta['publisher'] as String;
    final version = meta['version'] as String;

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
}
